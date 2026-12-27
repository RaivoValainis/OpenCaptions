//! Mobile + Desktop FFI facade (structured for `flutter_rust_bridge` v2).
//! Deliberately excludes `ocap-cli` and `ocap-mcp` so mobile builds stay lean.

use ocap_ai::audio::{read_wav_16k_mono_f32, EnergyVad, SAMPLE_RATE_HZ};
use ocap_ai::downloader::{download_model, DownloadConfig, ModelStore};
use ocap_ai::{ModelRegistry, VadEngine};
use ocap_render::evaluate_caption_frame;
use ocap_schema::{export_srt, CaptionTemplate, Language, Project};
use ocap_timeline::{trim_silences, TimelineAction, TimelineEngine};
use std::path::Path;

fn parse_lang(code: &str) -> Language {
    match code.to_ascii_lowercase().as_str() {
        "lv" => Language::Lv,
        "en" => Language::En,
        "ru" => Language::Ru,
        _ => Language::Auto,
    }
}

pub fn create_project_json(name: &str, language_code: &str) -> Result<String, String> {
    let project = Project::new(name, parse_lang(language_code));
    project.validate().map_err(|e| e.to_string())?;
    serde_json::to_string_pretty(&project).map_err(|e| e.to_string())
}

pub fn list_models_json() -> Result<String, String> {
    serde_json::to_string_pretty(&ModelRegistry::catalog()).map_err(|e| e.to_string())
}

pub fn model_store_status_json(store_root: &str) -> Result<String, String> {
    let store = ModelStore::new(store_root);
    serde_json::to_string_pretty(&store.status_all()).map_err(|e| e.to_string())
}

pub fn download_model_json(store_root: &str, model_id: &str) -> Result<String, String> {
    let spec =
        ModelRegistry::find(model_id).ok_or_else(|| format!("unknown model id: {model_id}"))?;
    let store = ModelStore::new(store_root);
    let report = download_model(&store, &spec, &DownloadConfig::default(), |_| {})
        .map_err(|e| e.to_string())?;
    serde_json::to_string_pretty(&report).map_err(|e| e.to_string())
}

pub fn remove_model_json(store_root: &str, model_id: &str) -> Result<String, String> {
    let store = ModelStore::new(store_root);
    let removed = store.remove_model(model_id).map_err(|e| e.to_string())?;
    serde_json::to_string(&serde_json::json!({ "model_id": model_id, "removed": removed }))
        .map_err(|e| e.to_string())
}

pub fn trim_silences_from_wav_json(
    wav_path: &str,
    min_pause_ms: u64,
    padding_ms: u64,
) -> Result<String, String> {
    let pcm = read_wav_16k_mono_f32(Path::new(wav_path)).map_err(|e| e.to_string())?;
    let total_ms = (pcm.len() as u64 * 1000) / SAMPLE_RATE_HZ as u64;
    let speech = EnergyVad::default()
        .detect_speech(&pcm)
        .map_err(|e| e.to_string())?;
    let kept = trim_silences(&speech, min_pause_ms, padding_ms, total_ms);
    serde_json::to_string_pretty(&kept).map_err(|e| e.to_string())
}

pub fn delete_words_json(project_json: &str, word_ids_json: &str) -> Result<String, String> {
    let project: Project = serde_json::from_str(project_json).map_err(|e| e.to_string())?;
    let ids: Vec<String> = serde_json::from_str(word_ids_json).map_err(|e| e.to_string())?;
    let mut engine = TimelineEngine::new(project);
    engine.apply(TimelineAction::DeleteWords(ids));
    serde_json::to_string_pretty(engine.project()).map_err(|e| e.to_string())
}

pub fn evaluate_caption_frame_json(
    project_json: &str,
    template_json: &str,
    time_ms: u64,
) -> Result<String, String> {
    let project: Project = serde_json::from_str(project_json).map_err(|e| e.to_string())?;
    let template: CaptionTemplate =
        serde_json::from_str(template_json).map_err(|e| e.to_string())?;
    template.validate().map_err(|e| e.to_string())?;
    let frame = evaluate_caption_frame(&template, &project.transcript, time_ms, &project.canvas);
    serde_json::to_string(&frame).map_err(|e| e.to_string())
}

pub fn export_srt_from_project_json(project_json: &str) -> Result<String, String> {
    let project: Project = serde_json::from_str(project_json).map_err(|e| e.to_string())?;
    Ok(export_srt(&project.transcript))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ffi_facade_end_to_end() {
        let proj = create_project_json("Mobile LV", "lv").unwrap();
        assert!(proj.contains("whisper-large-v3-lv-late-cv19"));

        let models = list_models_json().unwrap();
        assert!(models.contains("gigaam-v3-e2e-rnnt"));
        assert!(models.contains("parakeet-tdt-0.6b-v2"));
        assert!(models.contains("translategemma-4b-q4km"));

        let srt = export_srt_from_project_json(&proj).unwrap();
        assert!(srt.is_empty());

        let status = model_store_status_json(&std::env::temp_dir().display().to_string()).unwrap();
        assert!(status.contains("silero-vad-v6"));
    }
}
