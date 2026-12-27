//! Mobile + Desktop FFI facade (structured for `flutter_rust_bridge` v2).
//! Deliberately excludes `ocap-cli` and `ocap-mcp` so mobile builds stay lean.

use ocap_ai::ModelRegistry;
use ocap_render::evaluate_caption_frame;
use ocap_schema::{export_srt, CaptionTemplate, Language, Project};
use ocap_timeline::{TimelineAction, TimelineEngine};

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
    }
}
