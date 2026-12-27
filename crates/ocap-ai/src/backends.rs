//! Clean inference backend adapters for `whisper.cpp` (LV/Auto),
//! `sherpa-onnx` (EN Parakeet TDT & RU GigaAM v3), and `llama.cpp` (TranslateGemma 4B).
//! Each adapter exposes pure argument builders & output parsers tested offline.

use crate::{realign_translated_words, AiError, AsrEngine, ModelSpec, TranslationEngine};
use ocap_schema::{Language, Transcript, TranscriptSegment, WordToken};
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::process::Command;

#[derive(Debug, Clone)]
pub struct WhisperCppBackend {
    pub binary_path: PathBuf,
    pub model_path: PathBuf,
}

impl WhisperCppBackend {
    pub fn new(binary_path: impl Into<PathBuf>, model_path: impl Into<PathBuf>) -> Self {
        Self {
            binary_path: binary_path.into(),
            model_path: model_path.into(),
        }
    }

    pub fn build_args(
        model_path: &Path,
        wav_path: &Path,
        language: Language,
        json_out_prefix: &Path,
    ) -> Vec<String> {
        let lang_arg = match language {
            Language::Lv => "lv",
            Language::En => "en",
            Language::Ru => "ru",
            Language::Auto => "auto",
        };
        vec![
            "-m".to_string(),
            model_path.display().to_string(),
            "-f".to_string(),
            wav_path.display().to_string(),
            "-l".to_string(),
            lang_arg.to_string(),
            "-ojf".to_string(),
            "-ml".to_string(),
            "1".to_string(),
            "-of".to_string(),
            json_out_prefix.display().to_string(),
        ]
    }

    /// Parse `whisper.cpp` `-ojf` full JSON output into clean UTF-8 `WordToken`s.
    /// Drops control tokens (`[_BEG_]`, `[_TT_*]`, `<|...|>`).
    pub fn parse_whisper_json(json_str: &str) -> Result<Vec<WordToken>, AiError> {
        let root: Value = serde_json::from_str(json_str)?;
        let segments = root
            .get("transcription")
            .and_then(Value::as_array)
            .ok_or_else(|| AiError::Inference("missing 'transcription' array".to_string()))?;

        let mut words = Vec::new();
        for seg in segments {
            if let Some(tokens) = seg.get("tokens").and_then(Value::as_array) {
                for tok in tokens {
                    let raw_text = tok.get("text").and_then(Value::as_str).unwrap_or("");
                    let trimmed = raw_text.trim();
                    if trimmed.is_empty()
                        || (trimmed.starts_with("[_") && trimmed.ends_with(']'))
                        || (trimmed.starts_with("<|") && trimmed.ends_with("|>"))
                    {
                        continue;
                    }
                    let start_ms = tok
                        .get("offsets")
                        .and_then(|o| o.get("from"))
                        .and_then(Value::as_u64)
                        .unwrap_or(0);
                    let end_ms = tok
                        .get("offsets")
                        .and_then(|o| o.get("to"))
                        .and_then(Value::as_u64)
                        .unwrap_or(start_ms);
                    let confidence = tok.get("p").and_then(Value::as_f64).unwrap_or(1.0);

                    if raw_text.starts_with(' ') || words.is_empty() {
                        words.push(WordToken {
                            id: format!("w{}", words.len() + 1),
                            text: trimmed.to_string(),
                            start_ms,
                            end_ms: end_ms.max(start_ms),
                            confidence,
                            deleted: false,
                            is_filler: false,
                            emphasis: false,
                        });
                    } else if let Some(last) = words.last_mut() {
                        last.text.push_str(trimmed);
                        last.end_ms = last.end_ms.max(end_ms);
                        last.confidence = (last.confidence + confidence) * 0.5;
                    }
                }
            }
        }
        Ok(words)
    }
}

impl AsrEngine for WhisperCppBackend {
    fn transcribe_wav(
        &self,
        wav_path: &str,
        language: Language,
    ) -> Result<Vec<WordToken>, AiError> {
        let out_prefix = std::env::temp_dir().join("ocap_whisper_out");
        let args = Self::build_args(&self.model_path, Path::new(wav_path), language, &out_prefix);
        let output = Command::new(&self.binary_path).args(&args).output()?;
        if !output.status.success() {
            return Err(AiError::Inference(format!(
                "whisper-cli failed: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        let json_path = out_prefix.with_extension("json");
        let raw = std::fs::read_to_string(&json_path)?;
        let _ = std::fs::remove_file(&json_path);
        Self::parse_whisper_json(&raw)
    }
}

#[derive(Debug, Clone)]
pub struct SherpaOnnxBackend {
    pub binary_path: PathBuf,
    pub model_dir: PathBuf,
    pub spec: ModelSpec,
}

impl SherpaOnnxBackend {
    pub fn new(
        binary_path: impl Into<PathBuf>,
        model_dir: impl Into<PathBuf>,
        spec: ModelSpec,
    ) -> Self {
        Self {
            binary_path: binary_path.into(),
            model_dir: model_dir.into(),
            spec,
        }
    }

    pub fn build_args(model_dir: &Path, spec: &ModelSpec, wav_path: &Path) -> Vec<String> {
        let mut args = vec![
            format!(
                "--encoder={}",
                model_dir.join("encoder.int8.onnx").display()
            ),
            format!("--decoder={}", model_dir.join("decoder.onnx").display()),
            format!("--joiner={}", model_dir.join("joiner.onnx").display()),
            format!("--tokens={}", model_dir.join("tokens.txt").display()),
            "--model-type=nemo_transducer".to_string(),
        ];
        // GigaAM v3 uses 64 mel filterbank bins instead of the NeMo default of 80.
        if spec.id.starts_with("gigaam-") {
            args.push("--feat-dim=64".to_string());
        }
        args.push(wav_path.display().to_string());
        args
    }

    /// Parse `sherpa-onnx-offline` JSON output merging SentencePiece (`▁`) tokens into words.
    pub fn parse_sherpa_json(json_str: &str) -> Result<Vec<WordToken>, AiError> {
        let root: Value = serde_json::from_str(json_str)?;
        let tokens = root
            .get("tokens")
            .and_then(Value::as_array)
            .ok_or_else(|| AiError::Inference("missing 'tokens' array".to_string()))?;
        let timestamps = root
            .get("timestamps")
            .and_then(Value::as_array)
            .ok_or_else(|| AiError::Inference("missing 'timestamps' array".to_string()))?;

        let mut words: Vec<WordToken> = Vec::new();
        for (idx, tok_val) in tokens.iter().enumerate() {
            let tok = tok_val.as_str().unwrap_or("");
            if tok.is_empty() {
                continue;
            }
            let ts_sec = timestamps.get(idx).and_then(Value::as_f64).unwrap_or(0.0);
            let ts_ms = (ts_sec * 1000.0).round().max(0.0) as u64;
            let starts_new = tok.starts_with('▁') || tok.starts_with(' ') || words.is_empty();
            let piece = tok.trim_start_matches(['▁', ' ']);
            if piece.is_empty() {
                continue;
            }

            if starts_new {
                if let Some(prev) = words.last_mut() {
                    prev.end_ms = prev.end_ms.max(ts_ms);
                }
                words.push(WordToken {
                    id: format!("w{}", words.len() + 1),
                    text: piece.to_string(),
                    start_ms: ts_ms,
                    end_ms: ts_ms + 80,
                    confidence: 1.0,
                    deleted: false,
                    is_filler: false,
                    emphasis: false,
                });
            } else if let Some(last) = words.last_mut() {
                last.text.push_str(piece);
                last.end_ms = last.end_ms.max(ts_ms + 80);
            }
        }
        Ok(words)
    }
}

impl AsrEngine for SherpaOnnxBackend {
    fn transcribe_wav(
        &self,
        wav_path: &str,
        _language: Language,
    ) -> Result<Vec<WordToken>, AiError> {
        let args = Self::build_args(&self.model_dir, &self.spec, Path::new(wav_path));
        let output = Command::new(&self.binary_path).args(&args).output()?;
        if !output.status.success() {
            return Err(AiError::Inference(format!(
                "sherpa-onnx-offline failed: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        let stdout = String::from_utf8_lossy(&output.stdout);
        let json_line = stdout
            .lines()
            .rev()
            .find(|l| l.trim_start().starts_with('{'))
            .ok_or_else(|| AiError::Inference("no JSON line in sherpa-onnx output".to_string()))?;
        Self::parse_sherpa_json(json_line)
    }
}

fn lang_label(lang: Language) -> (&'static str, &'static str) {
    match lang {
        Language::Lv => ("Latvian", "lv"),
        Language::En => ("English", "en"),
        Language::Ru => ("Russian", "ru"),
        Language::Auto => ("auto-detected language", "auto"),
    }
}

pub fn format_translategemma_prompt(text: &str, from: Language, to: Language) -> String {
    let (src_name, src_code) = lang_label(from);
    let (tgt_name, tgt_code) = lang_label(to);
    format!(
        "You are a professional {src_name} ({src_code}) to {tgt_name} ({tgt_code}) subtitle translator. Translate only the text naturally and preserve tone. Output only the translation.\n\n{text}"
    )
}

#[derive(Debug, Clone)]
pub struct LlamaCppTranslator {
    pub binary_path: PathBuf,
    pub model_path: PathBuf,
}

impl LlamaCppTranslator {
    pub fn new(binary_path: impl Into<PathBuf>, model_path: impl Into<PathBuf>) -> Self {
        Self {
            binary_path: binary_path.into(),
            model_path: model_path.into(),
        }
    }
}

impl TranslationEngine for LlamaCppTranslator {
    fn translate(&self, text: &str, from: Language, to: Language) -> Result<String, AiError> {
        let prompt = format_translategemma_prompt(text, from, to);
        let output = Command::new(&self.binary_path)
            .args([
                "-m",
                &self.model_path.display().to_string(),
                "-p",
                &prompt,
                "-n",
                "256",
                "--no-display-prompt",
            ])
            .output()?;
        if !output.status.success() {
            return Err(AiError::Inference(format!(
                "llama-cli failed: {}",
                String::from_utf8_lossy(&output.stderr)
            )));
        }
        Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
    }
}

/// Translate every segment of a transcript and re-project words onto the source timestamps.
pub fn translate_transcript_preserving_timing(
    engine: &dyn TranslationEngine,
    transcript: &Transcript,
    target: Language,
) -> Result<Transcript, AiError> {
    let mut translated_segments = Vec::with_capacity(transcript.segments.len());

    for seg in &transcript.segments {
        let active: Vec<&WordToken> = seg.words.iter().filter(|w| !w.deleted).collect();
        if active.is_empty() {
            continue;
        }
        let source_text = active
            .iter()
            .map(|w| w.text.as_str())
            .collect::<Vec<_>>()
            .join(" ");
        let translated_text = engine.translate(&source_text, transcript.language, target)?;
        let words = realign_translated_words(&seg.words, &translated_text);
        translated_segments.push(TranscriptSegment {
            id: format!("{}-{}", seg.id, target.as_code()),
            speaker: seg.speaker.clone(),
            start_ms: words.first().map(|w| w.start_ms).unwrap_or(seg.start_ms),
            end_ms: words.last().map(|w| w.end_ms).unwrap_or(seg.end_ms),
            words,
        });
    }

    Ok(Transcript {
        language: target,
        model_id: "translategemma-4b-q4km".to_string(),
        segments: translated_segments,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ModelRegistry;

    #[test]
    fn parses_whisper_json_with_latvian_diacritics_and_strips_control_tokens() {
        let sample = r#"{
          "transcription": [{
            "tokens": [
              { "text": "[_BEG_]", "offsets": { "from": 0, "to": 0 }, "p": 1.0 },
              { "text": " Sve", "offsets": { "from": 100, "to": 250 }, "p": 0.96 },
              { "text": "iki,", "offsets": { "from": 250, "to": 420 }, "p": 0.98 },
              { "text": " ātri", "offsets": { "from": 450, "to": 700 }, "p": 0.95 },
              { "text": "[_TT_100]", "offsets": { "from": 700, "to": 700 }, "p": 1.0 }
            ]
          }]
        }"#;

        let words = WhisperCppBackend::parse_whisper_json(sample).unwrap();
        assert_eq!(words.len(), 2);
        assert_eq!(words[0].text, "Sveiki,");
        assert_eq!(words[0].start_ms, 100);
        assert_eq!(words[0].end_ms, 420);
        assert_eq!(words[1].text, "ātri");
    }

    #[test]
    fn sherpa_args_include_feat_dim_64_for_gigaam_only() {
        let gigaam = ModelRegistry::find("gigaam-v3-e2e-rnnt").unwrap();
        let parakeet = ModelRegistry::find("parakeet-tdt-0.6b-v2").unwrap();
        let g_args =
            SherpaOnnxBackend::build_args(Path::new("/m/ru"), &gigaam, Path::new("/a.wav"));
        let p_args =
            SherpaOnnxBackend::build_args(Path::new("/m/en"), &parakeet, Path::new("/a.wav"));

        assert!(g_args.iter().any(|a| a == "--feat-dim=64"));
        assert!(!p_args.iter().any(|a| a.starts_with("--feat-dim")));
    }

    #[test]
    fn parses_sherpa_sentencepiece_tokens_for_en_and_ru() {
        let ru_json = r#"{
          "tokens": ["▁При", "вет", "▁мир"],
          "timestamps": [0.12, 0.28, 0.55]
        }"#;
        let words = SherpaOnnxBackend::parse_sherpa_json(ru_json).unwrap();
        assert_eq!(words.len(), 2);
        assert_eq!(words[0].text, "Привет");
        assert_eq!(words[0].start_ms, 120);
        assert_eq!(words[1].text, "мир");
        assert_eq!(words[1].start_ms, 550);
    }

    struct MockTranslator;
    impl TranslationEngine for MockTranslator {
        fn translate(&self, text: &str, _from: Language, to: Language) -> Result<String, AiError> {
            Ok(match (text, to) {
                ("Sveiki draugi", Language::En) => "Hello my friends".to_string(),
                ("Sveiki draugi", Language::Ru) => "Привет мои друзья".to_string(),
                _ => text.to_string(),
            })
        }
    }

    #[test]
    fn translates_transcript_preserving_timing() {
        let src = Transcript {
            language: Language::Lv,
            model_id: "whisper-large-v3-lv-late-cv19".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: None,
                start_ms: 1000,
                end_ms: 2200,
                words: vec![
                    WordToken {
                        id: "w1".to_string(),
                        text: "Sveiki".to_string(),
                        start_ms: 1000,
                        end_ms: 1500,
                        confidence: 0.99,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                    WordToken {
                        id: "w2".to_string(),
                        text: "draugi".to_string(),
                        start_ms: 1500,
                        end_ms: 2200,
                        confidence: 0.99,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                ],
            }],
        };

        let en =
            translate_transcript_preserving_timing(&MockTranslator, &src, Language::En).unwrap();
        assert_eq!(en.language, Language::En);
        assert_eq!(en.segments[0].words.len(), 3);
        assert_eq!(en.segments[0].start_ms, 1000);
        assert_eq!(en.segments[0].end_ms, 2200);

        let ru =
            translate_transcript_preserving_timing(&MockTranslator, &src, Language::Ru).unwrap();
        assert_eq!(ru.segments[0].words[0].text, "Привет");
    }
}
