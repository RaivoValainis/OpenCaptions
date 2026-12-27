//! Desktop-only Model Context Protocol (MCP) stdio JSON-RPC 2.0 server.
//! Excluded from iOS and Android builds via dependency graph and target cfg guards.

#![cfg(not(any(target_os = "ios", target_os = "android")))]

use ocap_ai::downloader::ModelStore;
use ocap_ai::{realign_translated_words, ModelRegistry};
use ocap_schema::{export_ass, export_srt, CaptionTemplate, Language, Project, WordToken};
use ocap_timeline::{detect_fillers, TimelineAction, TimelineEngine};
use serde_json::{json, Value};
use std::io::{self, BufRead, Write};
use std::path::Path;

pub const PROTOCOL_VERSION: &str = "2024-11-05";

pub fn list_tools() -> Value {
    json!({
        "tools": [
            {
                "name": "ocap_list_models",
                "description": "List all on-device ungated LV/EN/RU ASR, translation, and Captions Magic models.",
                "inputSchema": { "type": "object", "properties": {} }
            },
            {
                "name": "ocap_model_status",
                "description": "Check local installation status and disk usage for every model pack.",
                "inputSchema": {
                    "type": "object",
                    "properties": { "store_dir": { "type": "string" } }
                }
            },
            {
                "name": "ocap_realign_translation",
                "description": "Re-align translated subtitle text proportionally onto source word timestamps.",
                "inputSchema": {
                    "type": "object",
                    "required": ["source_words", "translated_text"],
                    "properties": {
                        "source_words": { "type": "array" },
                        "translated_text": { "type": "string" }
                    }
                }
            },
            {
                "name": "ocap_list_templates",
                "description": "List validated viral subtitle templates from a directory.",
                "inputSchema": {
                    "type": "object",
                    "properties": { "templates_dir": { "type": "string", "default": "templates" } }
                }
            },
            {
                "name": "ocap_create_project",
                "description": "Create a new portable .ocap.json project for lv, en, ru, or auto.",
                "inputSchema": {
                    "type": "object",
                    "required": ["name", "language"],
                    "properties": {
                        "name": { "type": "string" },
                        "language": { "type": "string", "enum": ["lv", "en", "ru", "auto"] }
                    }
                }
            },
            {
                "name": "ocap_delete_words",
                "description": "Perform transcript-first ripple delete by word token IDs.",
                "inputSchema": {
                    "type": "object",
                    "required": ["project", "word_ids"],
                    "properties": {
                        "project": { "type": "object" },
                        "word_ids": { "type": "array", "items": { "type": "string" } }
                    }
                }
            },
            {
                "name": "ocap_detect_fillers",
                "description": "Detect LV/EN/RU filler words inside a project's transcript.",
                "inputSchema": {
                    "type": "object",
                    "required": ["project"],
                    "properties": { "project": { "type": "object" } }
                }
            },
            {
                "name": "ocap_export_srt",
                "description": "Export active (non-deleted) transcript words to UTF-8 SRT.",
                "inputSchema": {
                    "type": "object",
                    "required": ["project"],
                    "properties": { "project": { "type": "object" } }
                }
            },
            {
                "name": "ocap_export_ass",
                "description": "Export active transcript words to UTF-8 karaoke ASS styled with a template.",
                "inputSchema": {
                    "type": "object",
                    "required": ["project", "template"],
                    "properties": {
                        "project": { "type": "object" },
                        "template": { "type": "object" }
                    }
                }
            }
        ]
    })
}

fn ok_response(id: Value, result: Value) -> Value {
    json!({ "jsonrpc": "2.0", "id": id, "result": result })
}

fn err_response(id: Value, code: i64, message: &str) -> Value {
    json!({ "jsonrpc": "2.0", "id": id, "error": { "code": code, "message": message } })
}

fn tool_text(value: Value) -> Value {
    let text = match value {
        Value::String(s) => s,
        other => serde_json::to_string_pretty(&other).unwrap_or_default(),
    };
    json!({ "content": [{ "type": "text", "text": text }] })
}

fn parse_lang(s: &str) -> Language {
    match s.to_ascii_lowercase().as_str() {
        "lv" => Language::Lv,
        "en" => Language::En,
        "ru" => Language::Ru,
        _ => Language::Auto,
    }
}

pub fn handle_request(req: &Value) -> Option<Value> {
    let id = req.get("id").cloned();
    let method = req.get("method").and_then(Value::as_str).unwrap_or("");
    let params = req.get("params").cloned().unwrap_or_else(|| json!({}));

    let id = id?;

    let resp = match method {
        "initialize" => ok_response(
            id,
            json!({
                "protocolVersion": PROTOCOL_VERSION,
                "capabilities": { "tools": {} },
                "serverInfo": { "name": "opencaptions-mcp", "version": env!("CARGO_PKG_VERSION") }
            }),
        ),
        "tools/list" => ok_response(id, list_tools()),
        "tools/call" => {
            let name = params.get("name").and_then(Value::as_str).unwrap_or("");
            let args = params
                .get("arguments")
                .cloned()
                .unwrap_or_else(|| json!({}));
            match call_tool(name, &args) {
                Ok(val) => ok_response(id, tool_text(val)),
                Err(msg) => ok_response(
                    id,
                    json!({ "isError": true, "content": [{ "type": "text", "text": msg }] }),
                ),
            }
        }
        _ => err_response(id, -32601, &format!("method not found: {method}")),
    };
    Some(resp)
}

fn call_tool(name: &str, args: &Value) -> Result<Value, String> {
    match name {
        "ocap_list_models" => {
            serde_json::to_value(ModelRegistry::catalog()).map_err(|e| e.to_string())
        }
        "ocap_model_status" => {
            let root = args
                .get("store_dir")
                .and_then(Value::as_str)
                .map(std::path::PathBuf::from)
                .unwrap_or_else(ModelStore::default_root);
            let store = ModelStore::new(root);
            serde_json::to_value(store.status_all()).map_err(|e| e.to_string())
        }
        "ocap_realign_translation" => {
            let source_words: Vec<WordToken> = serde_json::from_value(
                args.get("source_words")
                    .cloned()
                    .ok_or_else(|| "missing 'source_words'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            let translated_text = args
                .get("translated_text")
                .and_then(Value::as_str)
                .ok_or_else(|| "missing 'translated_text'".to_string())?;
            serde_json::to_value(realign_translated_words(&source_words, translated_text))
                .map_err(|e| e.to_string())
        }
        "ocap_list_templates" => {
            let dir = args
                .get("templates_dir")
                .and_then(Value::as_str)
                .unwrap_or("templates");
            let entries = std::fs::read_dir(Path::new(dir)).map_err(|e| e.to_string())?;
            let mut templates = Vec::new();
            for entry in entries.flatten() {
                let path = entry.path();
                if path.extension().and_then(|s| s.to_str()) == Some("json") {
                    let raw = std::fs::read_to_string(&path).map_err(|e| e.to_string())?;
                    let tpl: CaptionTemplate =
                        serde_json::from_str(&raw).map_err(|e| e.to_string())?;
                    tpl.validate().map_err(|e| e.to_string())?;
                    templates.push(tpl);
                }
            }
            templates.sort_by(|a, b| a.id.cmp(&b.id));
            serde_json::to_value(templates).map_err(|e| e.to_string())
        }
        "ocap_create_project" => {
            let name = args
                .get("name")
                .and_then(Value::as_str)
                .ok_or_else(|| "missing 'name'".to_string())?;
            let lang = args
                .get("language")
                .and_then(Value::as_str)
                .map(parse_lang)
                .unwrap_or(Language::Lv);
            let project = Project::new(name, lang);
            serde_json::to_value(project).map_err(|e| e.to_string())
        }
        "ocap_delete_words" => {
            let project: Project = serde_json::from_value(
                args.get("project")
                    .cloned()
                    .ok_or_else(|| "missing 'project'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            let ids: Vec<String> = serde_json::from_value(
                args.get("word_ids")
                    .cloned()
                    .ok_or_else(|| "missing 'word_ids'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            let mut engine = TimelineEngine::new(project);
            engine.apply(TimelineAction::DeleteWords(ids));
            serde_json::to_value(engine.project()).map_err(|e| e.to_string())
        }
        "ocap_detect_fillers" => {
            let mut project: Project = serde_json::from_value(
                args.get("project")
                    .cloned()
                    .ok_or_else(|| "missing 'project'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            let flagged = detect_fillers(&mut project.transcript);
            Ok(json!({ "flagged_count": flagged, "project": project }))
        }
        "ocap_export_srt" => {
            let project: Project = serde_json::from_value(
                args.get("project")
                    .cloned()
                    .ok_or_else(|| "missing 'project'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            Ok(Value::String(export_srt(&project.transcript)))
        }
        "ocap_export_ass" => {
            let project: Project = serde_json::from_value(
                args.get("project")
                    .cloned()
                    .ok_or_else(|| "missing 'project'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            let template: CaptionTemplate = serde_json::from_value(
                args.get("template")
                    .cloned()
                    .ok_or_else(|| "missing 'template'".to_string())?,
            )
            .map_err(|e| e.to_string())?;
            template.validate().map_err(|e| e.to_string())?;
            Ok(Value::String(export_ass(
                &project.transcript,
                &template,
                &project.canvas,
            )))
        }
        other => Err(format!("unknown tool: {other}")),
    }
}

pub fn run_stdio_server() -> io::Result<()> {
    let stdin = io::stdin();
    let mut stdout = io::stdout();

    for line in stdin.lock().lines() {
        let line = line?;
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let resp = match serde_json::from_str::<Value>(trimmed) {
            Ok(req) => handle_request(&req),
            Err(e) => Some(err_response(
                Value::Null,
                -32700,
                &format!("parse error: {e}"),
            )),
        };
        if let Some(payload) = resp {
            writeln!(stdout, "{}", serde_json::to_string(&payload).unwrap())?;
            stdout.flush()?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mcp_initialize_and_list_tools() {
        let init = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": {}
        }))
        .unwrap();
        assert_eq!(init["result"]["serverInfo"]["name"], "opencaptions-mcp");

        let tools = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 2,
            "method": "tools/list",
            "params": {}
        }))
        .unwrap();
        let arr = tools["result"]["tools"].as_array().unwrap();
        assert_eq!(arr.len(), 9);
    }

    #[test]
    fn mcp_create_project_and_list_models() {
        let models = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 3,
            "method": "tools/call",
            "params": { "name": "ocap_list_models", "arguments": {} }
        }))
        .unwrap();
        let txt = models["result"]["content"][0]["text"].as_str().unwrap();
        assert!(txt.contains("whisper-large-v3-lv-late-cv19"));

        let created = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 4,
            "method": "tools/call",
            "params": {
                "name": "ocap_create_project",
                "arguments": { "name": "Agent LV Reel", "language": "lv" }
            }
        }))
        .unwrap();
        let proj_txt = created["result"]["content"][0]["text"].as_str().unwrap();
        assert!(proj_txt.contains("Agent LV Reel"));
        assert!(proj_txt.contains("whisper-large-v3-lv-late-cv19"));
    }

    #[test]
    fn mcp_model_status_and_realign_translation() {
        let status = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 5,
            "method": "tools/call",
            "params": {
                "name": "ocap_model_status",
                "arguments": { "store_dir": std::env::temp_dir().display().to_string() }
            }
        }))
        .unwrap();
        assert!(status["result"]["content"][0]["text"]
            .as_str()
            .unwrap()
            .contains("silero-vad-v6"));

        let aligned = handle_request(&json!({
            "jsonrpc": "2.0",
            "id": 6,
            "method": "tools/call",
            "params": {
                "name": "ocap_realign_translation",
                "arguments": {
                    "source_words": [
                        { "id": "w1", "text": "Sveiki", "start_ms": 0, "end_ms": 600, "confidence": 1.0, "deleted": false, "is_filler": false, "emphasis": false }
                    ],
                    "translated_text": "Hello there"
                }
            }
        }))
        .unwrap();
        assert!(aligned["result"]["content"][0]["text"]
            .as_str()
            .unwrap()
            .contains("Hello"));
    }

    #[test]
    fn mcp_notification_returns_none() {
        let res = handle_request(&json!({
            "jsonrpc": "2.0",
            "method": "notifications/initialized"
        }));
        assert!(res.is_none());
    }
}
