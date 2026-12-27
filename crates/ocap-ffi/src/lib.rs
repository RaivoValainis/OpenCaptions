//! Mobile + Desktop FFI facade with real C-ABI (`extern "C"`) exports for `dart:ffi`.
//! Deliberately excludes `ocap-cli` and `ocap-mcp` so mobile builds stay lean.

use ocap_ai::audio::{read_wav_16k_mono_f32, EnergyVad, SAMPLE_RATE_HZ};
use ocap_ai::downloader::{download_model, DownloadConfig, ModelStore};
use ocap_ai::{ModelRegistry, VadEngine};
use ocap_render::evaluate_caption_frame;
use ocap_schema::{export_ass, export_srt, CaptionTemplate, Language, Project};
use ocap_timeline::{detect_fillers, trim_silences, TimelineAction, TimelineEngine};
use std::ffi::{CStr, CString};
use std::os::raw::c_char;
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

pub fn detect_fillers_json(project_json: &str) -> Result<String, String> {
    let mut project: Project = serde_json::from_str(project_json).map_err(|e| e.to_string())?;
    let flagged = detect_fillers(&mut project.transcript);
    serde_json::to_string(&serde_json::json!({
        "flagged_count": flagged,
        "project": project
    }))
    .map_err(|e| e.to_string())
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

pub fn export_ass_from_project_json(
    project_json: &str,
    template_json: &str,
) -> Result<String, String> {
    let project: Project = serde_json::from_str(project_json).map_err(|e| e.to_string())?;
    let template: CaptionTemplate =
        serde_json::from_str(template_json).map_err(|e| e.to_string())?;
    template.validate().map_err(|e| e.to_string())?;
    Ok(export_ass(&project.transcript, &template, &project.canvas))
}

// --- C-ABI (`dart:ffi`) Envelope Helpers & Exports ---

fn read_c_str(ptr: *const c_char) -> Result<String, String> {
    if ptr.is_null() {
        return Err("null C string pointer".to_string());
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_str()
        .map(|s| s.to_string())
        .map_err(|e| format!("invalid UTF-8: {e}"))
}

fn envelope_to_c(result: Result<String, String>) -> *mut c_char {
    let json = match result {
        Ok(data) => serde_json::json!({ "ok": true, "data": data }),
        Err(err) => serde_json::json!({ "ok": false, "error": err }),
    };
    let s = json.to_string();
    CString::new(s)
        .unwrap_or_else(|_| CString::new(r#"{"ok":false,"error":"nul byte in output"}"#).unwrap())
        .into_raw()
}

/// # Safety
/// `name` and `lang` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_create_project_json(
    name: *const c_char,
    lang: *const c_char,
) -> *mut c_char {
    let res = (|| create_project_json(&read_c_str(name)?, &read_c_str(lang)?))();
    envelope_to_c(res)
}

#[no_mangle]
pub extern "C" fn ocap_list_models_json() -> *mut c_char {
    envelope_to_c(list_models_json())
}

/// # Safety
/// `store_root` must be a valid null-terminated UTF-8 C string.
#[no_mangle]
pub extern "C" fn ocap_model_store_status_json(store_root: *const c_char) -> *mut c_char {
    let res = (|| model_store_status_json(&read_c_str(store_root)?))();
    envelope_to_c(res)
}

/// # Safety
/// `store_root` and `model_id` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_download_model_json(
    store_root: *const c_char,
    model_id: *const c_char,
) -> *mut c_char {
    let res = (|| download_model_json(&read_c_str(store_root)?, &read_c_str(model_id)?))();
    envelope_to_c(res)
}

/// # Safety
/// `store_root` and `model_id` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_remove_model_json(
    store_root: *const c_char,
    model_id: *const c_char,
) -> *mut c_char {
    let res = (|| remove_model_json(&read_c_str(store_root)?, &read_c_str(model_id)?))();
    envelope_to_c(res)
}

/// # Safety
/// `project_json` and `word_ids_json` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_delete_words_json(
    project_json: *const c_char,
    word_ids_json: *const c_char,
) -> *mut c_char {
    let res = (|| delete_words_json(&read_c_str(project_json)?, &read_c_str(word_ids_json)?))();
    envelope_to_c(res)
}

/// # Safety
/// `project_json` must be a valid null-terminated UTF-8 C string.
#[no_mangle]
pub extern "C" fn ocap_detect_fillers_json(project_json: *const c_char) -> *mut c_char {
    let res = (|| detect_fillers_json(&read_c_str(project_json)?))();
    envelope_to_c(res)
}

/// # Safety
/// `project_json` and `template_json` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_evaluate_caption_frame_json(
    project_json: *const c_char,
    template_json: *const c_char,
    time_ms: u64,
) -> *mut c_char {
    let res = (|| {
        evaluate_caption_frame_json(
            &read_c_str(project_json)?,
            &read_c_str(template_json)?,
            time_ms,
        )
    })();
    envelope_to_c(res)
}

/// # Safety
/// `project_json` must be a valid null-terminated UTF-8 C string.
#[no_mangle]
pub extern "C" fn ocap_export_srt_json(project_json: *const c_char) -> *mut c_char {
    let res = (|| export_srt_from_project_json(&read_c_str(project_json)?))();
    envelope_to_c(res)
}

/// # Safety
/// `project_json` and `template_json` must be valid null-terminated UTF-8 C strings.
#[no_mangle]
pub extern "C" fn ocap_export_ass_json(
    project_json: *const c_char,
    template_json: *const c_char,
) -> *mut c_char {
    let res =
        (|| export_ass_from_project_json(&read_c_str(project_json)?, &read_c_str(template_json)?))(
        );
    envelope_to_c(res)
}

/// Free a C string previously returned by any `ocap_*` C-ABI function.
/// # Safety
/// `ptr` must be null or returned by this library and freed at most once.
#[no_mangle]
pub unsafe extern "C" fn ocap_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        let _ = CString::from_raw(ptr);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn take_c_string(ptr: *mut c_char) -> serde_json::Value {
        let s = unsafe { CStr::from_ptr(ptr) }.to_str().unwrap().to_string();
        unsafe { ocap_free_string(ptr) };
        serde_json::from_str(&s).unwrap()
    }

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

    #[test]
    fn c_abi_exports_round_trip_safely() {
        let name = CString::new("Rīga Reel").unwrap();
        let lang = CString::new("lv").unwrap();
        let env = take_c_string(ocap_create_project_json(name.as_ptr(), lang.as_ptr()));
        assert_eq!(env["ok"], true);
        let proj_str = env["data"].as_str().unwrap().to_string();
        assert!(proj_str.contains("Rīga Reel"));

        let models_env = take_c_string(ocap_list_models_json());
        assert_eq!(models_env["ok"], true);
        assert!(models_env["data"]
            .as_str()
            .unwrap()
            .contains("whisper-large-v3-lv-late-cv19"));

        let proj_c = CString::new(proj_str).unwrap();
        let filler_env = take_c_string(ocap_detect_fillers_json(proj_c.as_ptr()));
        assert_eq!(filler_env["ok"], true);

        let err_env = take_c_string(ocap_export_srt_json(std::ptr::null()));
        assert_eq!(err_env["ok"], false);
    }
}
