pub mod audio;
pub mod backends;
pub mod downloader;
pub mod dsp;

use ocap_schema::{Language, WordToken};
use ocap_timeline::TimeRange;
use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum AiError {
    #[error("model not installed locally: {0}")]
    ModelNotInstalled(String),
    #[error("native backend feature not enabled: {0}")]
    BackendUnavailable(&'static str),
    #[error("inference error: {0}")]
    Inference(String),
    #[error("download error: {0}")]
    Download(String),
    #[error("sha256 mismatch for {file}: expected {expected}, got {actual}")]
    ChecksumMismatch {
        file: String,
        expected: String,
        actual: String,
    },
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
    #[error("json error: {0}")]
    Json(#[from] serde_json::Error),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ModelKind {
    Asr,
    Translation,
    Vad,
    Denoise,
    FaceLandmarker,
    SubjectCutout,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum InferenceRuntime {
    WhisperCpp,
    SherpaOnnx,
    LlamaCpp,
    OnnxRuntime,
    RustNative,
    MediaPipe,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ModelFileSpec {
    pub filename: &'static str,
    pub primary_url: &'static str,
    pub fallback_urls: &'static [&'static str],
    pub expected_sha256: Option<&'static str>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ModelSpec {
    pub id: &'static str,
    pub display_name: &'static str,
    pub kind: ModelKind,
    pub runtime: InferenceRuntime,
    pub languages: &'static [&'static str],
    pub size_mb: u32,
    pub quantization: &'static str,
    pub license: &'static str,
    pub ungated: bool,
    pub primary_url: &'static str,
    pub fallback_urls: &'static [&'static str],
    pub files: &'static [ModelFileSpec],
    pub notes: &'static str,
}

const LV_WHISPER_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "ggml-model-q4_k.bin",
    primary_url: "https://huggingface.co/AiLab-IMCS-UL/whisper-large-v3-lv-late-cv19/resolve/main/ggml-model-q4_k.bin",
    fallback_urls: &[
        "https://huggingface.co/AiLab-IMCS-UL/whisper-large-v3-lv-late-cv19/resolve/main/ggml-model-q5_0.bin",
    ],
    expected_sha256: None,
}];

const PARAKEET_V2_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8.tar.bz2",
    primary_url: "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8.tar.bz2",
    fallback_urls: &[],
    expected_sha256: None,
}];

const PARAKEET_V3_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2",
    primary_url: "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2",
    fallback_urls: &[],
    expected_sha256: None,
}];

const GIGAAM_V3_FILES: &[ModelFileSpec] = &[
    ModelFileSpec {
        filename: "encoder.int8.onnx",
        primary_url: "https://huggingface.co/Alexxerm/gigaam-v3-e2e-rnnt-sherpa-onnx/resolve/main/encoder.int8.onnx",
        fallback_urls: &[
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-transducer-giga-am-v3-russian-2025-12-16/resolve/main/encoder.int8.onnx",
        ],
        expected_sha256: None,
    },
    ModelFileSpec {
        filename: "decoder.onnx",
        primary_url: "https://huggingface.co/Alexxerm/gigaam-v3-e2e-rnnt-sherpa-onnx/resolve/main/decoder.onnx",
        fallback_urls: &[
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-transducer-giga-am-v3-russian-2025-12-16/resolve/main/decoder.onnx",
        ],
        expected_sha256: None,
    },
    ModelFileSpec {
        filename: "joiner.onnx",
        primary_url: "https://huggingface.co/Alexxerm/gigaam-v3-e2e-rnnt-sherpa-onnx/resolve/main/joiner.onnx",
        fallback_urls: &[
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-transducer-giga-am-v3-russian-2025-12-16/resolve/main/joiner.onnx",
        ],
        expected_sha256: None,
    },
    ModelFileSpec {
        filename: "tokens.txt",
        primary_url: "https://huggingface.co/Alexxerm/gigaam-v3-e2e-rnnt-sherpa-onnx/resolve/main/tokens.txt",
        fallback_urls: &[
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-transducer-giga-am-v3-russian-2025-12-16/resolve/main/tokens.txt",
        ],
        expected_sha256: None,
    },
];

const WHISPER_TURBO_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "ggml-large-v3-turbo-q5_0.bin",
    primary_url:
        "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin",
    fallback_urls: &[
        "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin",
    ],
    expected_sha256: None,
}];

const TRANSLATEGEMMA_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "translategemma-4b-it.Q4_K_M.gguf",
    primary_url: "https://huggingface.co/mradermacher/translategemma-4b-it-GGUF/resolve/main/translategemma-4b-it.Q4_K_M.gguf",
    fallback_urls: &[
        "https://huggingface.co/hlevring/translategemma-4b-it-GGUF/resolve/main/translategemma-4b-it-Q5_K_M-q8emb.gguf",
    ],
    expected_sha256: None,
}];

const NLLB_FILES: &[ModelFileSpec] = &[
    ModelFileSpec {
        filename: "encoder_model_quantized.onnx",
        primary_url: "https://huggingface.co/Xenova/nllb-200-distilled-600M/resolve/main/onnx/encoder_model_quantized.onnx",
        fallback_urls: &[],
        expected_sha256: None,
    },
    ModelFileSpec {
        filename: "decoder_model_quantized.onnx",
        primary_url: "https://huggingface.co/Xenova/nllb-200-distilled-600M/resolve/main/onnx/decoder_model_quantized.onnx",
        fallback_urls: &[],
        expected_sha256: None,
    },
    ModelFileSpec {
        filename: "tokenizer.json",
        primary_url: "https://huggingface.co/Xenova/nllb-200-distilled-600M/resolve/main/tokenizer.json",
        fallback_urls: &[],
        expected_sha256: None,
    },
];

const SILERO_VAD_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "silero_vad.onnx",
    primary_url:
        "https://github.com/snakers4/silero-vad/raw/master/src/silero_vad/data/silero_vad.onnx",
    fallback_urls: &[],
    expected_sha256: None,
}];

const DEEPFILTER_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "deepfilternet-v3-latest.tar.gz",
    primary_url: "https://github.com/Rikorose/DeepFilterNet/releases/latest",
    fallback_urls: &[],
    expected_sha256: None,
}];

const MEDIAPIPE_FACE_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "face_landmarker.task",
    primary_url: "https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/latest/face_landmarker.task",
    fallback_urls: &[],
    expected_sha256: None,
}];

const MODNET_FILES: &[ModelFileSpec] = &[ModelFileSpec {
    filename: "model_fp16.onnx",
    primary_url:
        "https://huggingface.co/onnx-community/modnet-webnn/resolve/main/onnx/model_fp16.onnx",
    fallback_urls: &[],
    expected_sha256: None,
}];

pub struct ModelRegistry;

impl ModelRegistry {
    pub fn catalog() -> Vec<ModelSpec> {
        vec![
            ModelSpec {
                id: "whisper-large-v3-lv-late-cv19",
                display_name: "Whisper Large v3 Latvian (AiLab LATE CV19)",
                kind: ModelKind::Asr,
                runtime: InferenceRuntime::WhisperCpp,
                languages: &["lv"],
                size_mb: 850,
                quantization: "GGML Q4_K",
                license: "Apache-2.0",
                ungated: true,
                primary_url: LV_WHISPER_FILES[0].primary_url,
                fallback_urls: LV_WHISPER_FILES[0].fallback_urls,
                files: LV_WHISPER_FILES,
                notes: "Ungated Apache-2.0. 3.2–4.8% clean WER on Latvian (vs ~19–29% stock Whisper v3).",
            },
            ModelSpec {
                id: "parakeet-tdt-0.6b-v2",
                display_name: "NVIDIA Parakeet TDT 0.6B v2 (English)",
                kind: ModelKind::Asr,
                runtime: InferenceRuntime::SherpaOnnx,
                languages: &["en"],
                size_mb: 480,
                quantization: "ONNX INT8",
                license: "CC-BY-4.0",
                ungated: true,
                primary_url: PARAKEET_V2_FILES[0].primary_url,
                fallback_urls: PARAKEET_V2_FILES[0].fallback_urls,
                files: PARAKEET_V2_FILES,
                notes: "~5.6–6.0% WER, 15–20x faster than Whisper Turbo, native word durations.",
            },
            ModelSpec {
                id: "parakeet-tdt-0.6b-v3",
                display_name: "NVIDIA Parakeet TDT 0.6B v3 (EN / 25 EU)",
                kind: ModelKind::Asr,
                runtime: InferenceRuntime::SherpaOnnx,
                languages: &["en", "eu"],
                size_mb: 520,
                quantization: "ONNX INT8",
                license: "CC-BY-4.0",
                ungated: true,
                primary_url: PARAKEET_V3_FILES[0].primary_url,
                fallback_urls: PARAKEET_V3_FILES[0].fallback_urls,
                files: PARAKEET_V3_FILES,
                notes: "Optional fast EU auto-detect pack (~6.3% EN WER).",
            },
            ModelSpec {
                id: "gigaam-v3-e2e-rnnt",
                display_name: "SberDevices GigaAM v3 E2E RNN-T (Russian)",
                kind: ModelKind::Asr,
                runtime: InferenceRuntime::SherpaOnnx,
                languages: &["ru"],
                size_mb: 230,
                quantization: "ONNX INT8",
                license: "MIT",
                ungated: true,
                primary_url: GIGAAM_V3_FILES[0].primary_url,
                fallback_urls: GIGAAM_V3_FILES[0].fallback_urls,
                files: GIGAAM_V3_FILES,
                notes: "Russian open-source SOTA with native punctuation & casing. Note: set feature_dim = 64 in sherpa-onnx.",
            },
            ModelSpec {
                id: "whisper-large-v3-turbo",
                display_name: "Whisper Large v3 Turbo (Code-Switching)",
                kind: ModelKind::Asr,
                runtime: InferenceRuntime::WhisperCpp,
                languages: &["lv", "en", "ru", "auto"],
                size_mb: 550,
                quantization: "GGML Q5_0",
                license: "MIT",
                ungated: true,
                primary_url: WHISPER_TURBO_FILES[0].primary_url,
                fallback_urls: WHISPER_TURBO_FILES[0].fallback_urls,
                files: WHISPER_TURBO_FILES,
                notes: "Recommended fallback for mixed LV+EN or RU+EN code-switching.",
            },
            ModelSpec {
                id: "translategemma-4b-q4km",
                display_name: "TranslateGemma 4B (Primary LV/EN/RU)",
                kind: ModelKind::Translation,
                runtime: InferenceRuntime::LlamaCpp,
                languages: &["lv", "en", "ru"],
                size_mb: 2450,
                quantization: "GGUF Q4_K_M",
                license: "Gemma Terms",
                ungated: true,
                primary_url: TRANSLATEGEMMA_FILES[0].primary_url,
                fallback_urls: TRANSLATEGEMMA_FILES[0].fallback_urls,
                files: TRANSLATEGEMMA_FILES,
                notes: "Ungated community GGUF mirror (no HF token required); display Gemma Terms attribution in-app. Best for >= 6 GB RAM.",
            },
            ModelSpec {
                id: "nllb-200-distilled-600m-int8",
                display_name: "Distilled NLLB-200 600M (Low-RAM Fallback)",
                kind: ModelKind::Translation,
                runtime: InferenceRuntime::OnnxRuntime,
                languages: &["lv", "en", "ru"],
                size_mb: 420,
                quantization: "ONNX INT8",
                license: "CC-BY-NC-4.0",
                ungated: true,
                primary_url: NLLB_FILES[0].primary_url,
                fallback_urls: NLLB_FILES[0].fallback_urls,
                files: NLLB_FILES,
                notes: "Direct 6-pair translation (lv<->en<->ru) for older phones.",
            },
            ModelSpec {
                id: "silero-vad-v6",
                display_name: "Silero VAD v6",
                kind: ModelKind::Vad,
                runtime: InferenceRuntime::OnnxRuntime,
                languages: &["all"],
                size_mb: 2,
                quantization: "ONNX FP32",
                license: "MIT",
                ungated: true,
                primary_url: SILERO_VAD_FILES[0].primary_url,
                fallback_urls: SILERO_VAD_FILES[0].fallback_urls,
                files: SILERO_VAD_FILES,
                notes: "Silence / dead-air detection & voice-paced teleprompter trigger.",
            },
            ModelSpec {
                id: "deepfilternet-v3",
                display_name: "DeepFilterNet v3",
                kind: ModelKind::Denoise,
                runtime: InferenceRuntime::RustNative,
                languages: &["all"],
                size_mb: 8,
                quantization: "Native",
                license: "MIT/Apache-2.0",
                ungated: true,
                primary_url: DEEPFILTER_FILES[0].primary_url,
                fallback_urls: DEEPFILTER_FILES[0].fallback_urls,
                files: DEEPFILTER_FILES,
                notes: "Rust-native offline voice isolation & background noise removal.",
            },
            ModelSpec {
                id: "mediapipe-face-landmarker",
                display_name: "MediaPipe Face Landmarker (468 + Iris)",
                kind: ModelKind::FaceLandmarker,
                runtime: InferenceRuntime::MediaPipe,
                languages: &["all"],
                size_mb: 4,
                quantization: "TFLite FP16",
                license: "Apache-2.0",
                ungated: true,
                primary_url: MEDIAPIPE_FACE_FILES[0].primary_url,
                fallback_urls: MEDIAPIPE_FACE_FILES[0].fallback_urls,
                files: MEDIAPIPE_FACE_FILES,
                notes: "Auto-zoom eye framing & Tier-1 GPU shader gaze correction.",
            },
            ModelSpec {
                id: "modnet-cutout",
                display_name: "MODNet Speaker Cutout",
                kind: ModelKind::SubjectCutout,
                runtime: InferenceRuntime::OnnxRuntime,
                languages: &["all"],
                size_mb: 25,
                quantization: "ONNX FP16",
                license: "Apache-2.0",
                ungated: true,
                primary_url: MODNET_FILES[0].primary_url,
                fallback_urls: MODNET_FILES[0].fallback_urls,
                files: MODNET_FILES,
                notes: "Speaker foreground matte for Android/Win/Linux (Apple Vision on Apple).",
            },
        ]
    }

    pub fn find(id: &str) -> Option<ModelSpec> {
        Self::catalog().into_iter().find(|m| m.id == id)
    }
}

/// Select the best on-device ASR model for the requested language and code-switching mode.
pub fn select_best_asr(language: Language, code_switching: bool) -> ModelSpec {
    let id = if code_switching || language == Language::Auto {
        "whisper-large-v3-turbo"
    } else {
        match language {
            Language::Lv => "whisper-large-v3-lv-late-cv19",
            Language::En => "parakeet-tdt-0.6b-v2",
            Language::Ru => "gigaam-v3-e2e-rnnt",
            Language::Auto => "whisper-large-v3-turbo",
        }
    };
    ModelRegistry::find(id).expect("built-in ASR model must exist")
}

/// Select TranslateGemma 4B when device RAM is >= 6144 MB, otherwise fall back to NLLB-200 600M.
pub fn select_best_translator(available_ram_mb: u32) -> ModelSpec {
    let id = if available_ram_mb >= 6144 {
        "translategemma-4b-q4km"
    } else {
        "nllb-200-distilled-600m-int8"
    };
    ModelRegistry::find(id).expect("built-in translator model must exist")
}

/// Distribute translated words proportionally across the source utterance's time span
/// weighted by character count so kinetic captions stay locked to speaker rhythm.
pub fn realign_translated_words(
    source_words: &[WordToken],
    translated_text: &str,
) -> Vec<WordToken> {
    let active: Vec<&WordToken> = source_words.iter().filter(|w| !w.deleted).collect();
    let tokens: Vec<&str> = translated_text.split_whitespace().collect();
    if active.is_empty() || tokens.is_empty() {
        return Vec::new();
    }

    let span_start = active.first().map(|w| w.start_ms).unwrap_or(0);
    let span_end = active.last().map(|w| w.end_ms).unwrap_or(span_start);
    let total_dur = span_end.saturating_sub(span_start).max(1);

    let weights: Vec<usize> = tokens.iter().map(|t| t.chars().count().max(1)).collect();
    let weight_sum: usize = weights.iter().sum::<usize>().max(1);

    let mut out = Vec::with_capacity(tokens.len());
    let mut cursor = span_start;
    let mut acc_weight = 0usize;

    for (idx, (tok, w)) in tokens.iter().zip(weights.iter()).enumerate() {
        acc_weight += *w;
        let next_end = if idx + 1 == tokens.len() {
            span_end
        } else {
            span_start + ((total_dur as u128 * acc_weight as u128) / weight_sum as u128) as u64
        };
        let end_ms = next_end.max(cursor);
        out.push(WordToken {
            id: format!("tr-w{}", idx + 1),
            text: (*tok).to_string(),
            start_ms: cursor,
            end_ms,
            confidence: 1.0,
            deleted: false,
            is_filler: false,
            emphasis: false,
        });
        cursor = end_ms;
    }

    out
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct FaceSample {
    pub time_ms: u64,
    pub eye_center_x: f64,
    pub eye_center_y: f64,
    pub face_height_ratio: f64,
}

// Trait contracts for feature-gated native C++/Rust backends (Milestone 2–3).
pub trait AsrEngine {
    fn transcribe_wav(&self, wav_path: &str, language: Language)
        -> Result<Vec<WordToken>, AiError>;
}

pub trait TranslationEngine {
    fn translate(&self, text: &str, from: Language, to: Language) -> Result<String, AiError>;
}

pub trait VadEngine {
    fn detect_speech(&self, pcm_16k: &[f32]) -> Result<Vec<TimeRange>, AiError>;
}

pub trait AudioDenoiser {
    fn denoise_pcm(&self, pcm_48k: &[f32]) -> Result<Vec<f32>, AiError>;
}

pub trait FaceTracker {
    fn track_faces(&self, video_path: &str) -> Result<Vec<FaceSample>, AiError>;
}

pub trait SubjectSegmenter {
    fn segment_alpha_mask(&self, rgba: &[u8], width: u32, height: u32) -> Result<Vec<u8>, AiError>;
}

pub trait GazeCorrector {
    fn correct_frame(&self, rgba: &[u8], width: u32, height: u32) -> Result<Vec<u8>, AiError>;
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn all_models_are_ungated_https_direct_downloads() {
        let catalog = ModelRegistry::catalog();
        assert_eq!(catalog.len(), 11);
        for m in &catalog {
            assert!(m.ungated, "model {} must be ungated", m.id);
            assert!(
                m.primary_url.starts_with("https://"),
                "model {} primary_url must be https://",
                m.id
            );
            assert!(!m.files.is_empty(), "model {} must list >= 1 file", m.id);
            for fb in m.fallback_urls {
                assert!(
                    fb.starts_with("https://"),
                    "model {} fallback_url must be https://",
                    m.id
                );
            }
            for f in m.files {
                assert!(
                    f.primary_url.starts_with("https://"),
                    "file {} in {} must be https://",
                    f.filename,
                    m.id
                );
                for fb in f.fallback_urls {
                    assert!(
                        fb.starts_with("https://"),
                        "fallback for {} in {} must be https://",
                        f.filename,
                        m.id
                    );
                }
            }
        }
        assert_eq!(
            ModelRegistry::find("gigaam-v3-e2e-rnnt")
                .unwrap()
                .files
                .len(),
            4
        );
        assert_eq!(
            ModelRegistry::find("nllb-200-distilled-600m-int8")
                .unwrap()
                .files
                .len(),
            3
        );
    }

    #[test]
    fn routes_best_asr_per_language() {
        assert_eq!(
            select_best_asr(Language::Lv, false).id,
            "whisper-large-v3-lv-late-cv19"
        );
        assert_eq!(
            select_best_asr(Language::En, false).id,
            "parakeet-tdt-0.6b-v2"
        );
        assert_eq!(
            select_best_asr(Language::Ru, false).id,
            "gigaam-v3-e2e-rnnt"
        );
        assert_eq!(
            select_best_asr(Language::Lv, true).id,
            "whisper-large-v3-turbo"
        );
        assert_eq!(
            select_best_asr(Language::Auto, false).id,
            "whisper-large-v3-turbo"
        );
    }

    #[test]
    fn routes_translator_by_ram() {
        assert_eq!(select_best_translator(8192).id, "translategemma-4b-q4km");
        assert_eq!(select_best_translator(6144).id, "translategemma-4b-q4km");
        assert_eq!(
            select_best_translator(3072).id,
            "nllb-200-distilled-600m-int8"
        );
    }

    #[test]
    fn realigns_translated_words_to_source_span() {
        let src = vec![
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
        ];

        let en = realign_translated_words(&src, "Hello my friends");
        assert_eq!(en.len(), 3);
        assert_eq!(en.first().unwrap().start_ms, 1000);
        assert_eq!(en.last().unwrap().end_ms, 2200);
        assert!(en[0].end_ms <= en[1].start_ms);
        assert!(en[1].end_ms <= en[2].start_ms);
    }
}
