use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::fmt::Write as _;
use thiserror::Error;
use uuid::Uuid;

pub const SCHEMA_VERSION: &str = "1.0.0";

#[derive(Debug, Error)]
pub enum SchemaError {
    #[error("unsupported schema version: {0} (expected {SCHEMA_VERSION})")]
    UnsupportedVersion(String),
    #[error("validation failed: {0}")]
    Validation(String),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Language {
    Lv,
    En,
    Ru,
    Auto,
}

impl Language {
    pub fn as_code(self) -> &'static str {
        match self {
            Language::Lv => "lv",
            Language::En => "en",
            Language::Ru => "ru",
            Language::Auto => "auto",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Canvas {
    pub width: u32,
    pub height: u32,
    pub fps: f64,
}

impl Default for Canvas {
    fn default() -> Self {
        Self {
            width: 1080,
            height: 1920,
            fps: 30.0,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MediaKind {
    Video,
    Audio,
    Image,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MediaAsset {
    pub id: String,
    pub path: String,
    pub kind: MediaKind,
    pub duration_ms: u64,
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub sample_rate_hz: Option<u32>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TrackKind {
    Video,
    Audio,
    Overlay,
    Caption,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Keyframe {
    pub time_ms: u64,
    pub scale: f64,
    pub pan_x: f64,
    pub pan_y: f64,
    pub opacity: f64,
    pub easing: String,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Clip {
    pub id: String,
    pub asset_id: String,
    pub source_start_ms: u64,
    pub source_end_ms: u64,
    pub timeline_start_ms: u64,
    pub volume: f64,
    pub crossfade_ms: u64,
    pub keyframes: Vec<Keyframe>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Track {
    pub id: String,
    pub kind: TrackKind,
    pub name: String,
    pub muted: bool,
    pub locked: bool,
    pub clips: Vec<Clip>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct WordToken {
    pub id: String,
    pub text: String,
    pub start_ms: u64,
    pub end_ms: u64,
    pub confidence: f64,
    pub deleted: bool,
    pub is_filler: bool,
    pub emphasis: bool,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TranscriptSegment {
    pub id: String,
    pub speaker: Option<String>,
    pub start_ms: u64,
    pub end_ms: u64,
    pub words: Vec<WordToken>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Transcript {
    pub language: Language,
    pub model_id: String,
    pub segments: Vec<TranscriptSegment>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EyeContactTier {
    Off,
    ShaderWarp,
    NeuralDesktop,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct MagicConfig {
    pub silence_trim_enabled: bool,
    pub min_pause_ms: u64,
    pub pause_padding_ms: u64,
    pub crossfade_ms: u64,
    pub denoise_enabled: bool,
    pub target_lufs: f64,
    pub auto_zoom_enabled: bool,
    pub auto_zoom_intensity: f64,
    pub subject_cutout_enabled: bool,
    pub eye_contact_tier: EyeContactTier,
}

impl Default for MagicConfig {
    fn default() -> Self {
        Self {
            silence_trim_enabled: true,
            min_pause_ms: 450,
            pause_padding_ms: 80,
            crossfade_ms: 20,
            denoise_enabled: true,
            target_lufs: -14.0,
            auto_zoom_enabled: false,
            auto_zoom_intensity: 0.35,
            subject_cutout_enabled: false,
            eye_contact_tier: EyeContactTier::Off,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Project {
    pub schema_version: String,
    pub id: String,
    pub name: String,
    pub canvas: Canvas,
    pub primary_language: Language,
    pub media_assets: Vec<MediaAsset>,
    pub tracks: Vec<Track>,
    pub transcript: Transcript,
    pub translations: BTreeMap<String, Transcript>,
    pub caption_style_id: String,
    pub magic_config: MagicConfig,
}

impl Project {
    pub fn new(name: impl Into<String>, primary_language: Language) -> Self {
        let model_id = match primary_language {
            Language::Lv => "whisper-large-v3-lv-late-cv19",
            Language::En => "parakeet-tdt-0.6b-v2",
            Language::Ru => "gigaam-v3-e2e-rnnt",
            Language::Auto => "whisper-large-v3-turbo",
        };
        Self {
            schema_version: SCHEMA_VERSION.to_string(),
            id: Uuid::new_v4().to_string(),
            name: name.into(),
            canvas: Canvas::default(),
            primary_language,
            media_assets: Vec::new(),
            tracks: vec![
                Track {
                    id: "track-video-main".to_string(),
                    kind: TrackKind::Video,
                    name: "Main Video".to_string(),
                    muted: false,
                    locked: false,
                    clips: Vec::new(),
                },
                Track {
                    id: "track-captions".to_string(),
                    kind: TrackKind::Caption,
                    name: "Captions".to_string(),
                    muted: false,
                    locked: false,
                    clips: Vec::new(),
                },
            ],
            transcript: Transcript {
                language: primary_language,
                model_id: model_id.to_string(),
                segments: Vec::new(),
            },
            translations: BTreeMap::new(),
            caption_style_id: "hormozi-pop".to_string(),
            magic_config: MagicConfig::default(),
        }
    }

    pub fn validate(&self) -> Result<(), SchemaError> {
        if self.schema_version != SCHEMA_VERSION {
            return Err(SchemaError::UnsupportedVersion(self.schema_version.clone()));
        }
        if self.id.trim().is_empty() || self.name.trim().is_empty() {
            return Err(SchemaError::Validation(
                "project id and name must be non-empty".to_string(),
            ));
        }
        if self.canvas.width < 16 || self.canvas.height < 16 || self.canvas.fps <= 0.0 {
            return Err(SchemaError::Validation(
                "invalid canvas dimensions or fps".to_string(),
            ));
        }
        for track in &self.tracks {
            for clip in &track.clips {
                if clip.source_end_ms < clip.source_start_ms {
                    return Err(SchemaError::Validation(format!(
                        "clip '{}' has source_end_ms < source_start_ms",
                        clip.id
                    )));
                }
            }
        }
        for seg in &self.transcript.segments {
            if seg.end_ms < seg.start_ms {
                return Err(SchemaError::Validation(format!(
                    "segment '{}' has end_ms < start_ms",
                    seg.id
                )));
            }
            for w in &seg.words {
                if w.end_ms < w.start_ms {
                    return Err(SchemaError::Validation(format!(
                        "word '{}' has end_ms < start_ms",
                        w.id
                    )));
                }
            }
        }
        Ok(())
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PositionAnchor {
    TopCenter,
    Center,
    BottomCenter,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TemplatePosition {
    pub x: f64,
    pub y: f64,
    pub anchor: PositionAnchor,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ZLayer {
    Foreground,
    BehindSubject,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TemplateColors {
    pub base: String,
    pub active_word: String,
    pub active_bg: Option<String>,
    pub stroke: Option<String>,
    pub stroke_width_ratio: f64,
    pub shadow: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AnimationType {
    Pop,
    KaraokePill,
    KaraokeFill,
    Fade,
    Bounce,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum EasingCurve {
    Linear,
    EaseOutCubic,
    EaseOutBack,
    Spring,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TemplateAnimation {
    #[serde(rename = "type")]
    pub anim_type: AnimationType,
    pub duration_ms: u64,
    pub easing: EasingCurve,
    pub active_scale: f64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct BilingualStyle {
    pub enabled: bool,
    pub secondary_scale: f64,
    pub secondary_color: String,
    pub gap_ratio: f64,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct CaptionTemplate {
    pub schema_version: String,
    pub id: String,
    pub name: String,
    pub description: String,
    pub font_family: String,
    pub font_weight: u16,
    pub font_size_ratio: f64,
    pub uppercase: bool,
    pub max_words_per_line: usize,
    pub max_lines: usize,
    pub position: TemplatePosition,
    pub z_layer: ZLayer,
    pub colors: TemplateColors,
    pub animation: TemplateAnimation,
    pub emoji_triggers: BTreeMap<String, String>,
    pub bilingual: BilingualStyle,
}

impl CaptionTemplate {
    pub fn validate(&self) -> Result<(), SchemaError> {
        if self.schema_version != SCHEMA_VERSION {
            return Err(SchemaError::UnsupportedVersion(self.schema_version.clone()));
        }
        if self.id.is_empty()
            || !self
                .id
                .chars()
                .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-')
        {
            return Err(SchemaError::Validation(format!(
                "template id '{}' must match ^[a-z0-9-]+$",
                self.id
            )));
        }
        if self.font_family.trim().is_empty() {
            return Err(SchemaError::Validation(
                "font_family must be non-empty".to_string(),
            ));
        }
        if !(100..=900).contains(&self.font_weight) {
            return Err(SchemaError::Validation(
                "font_weight must be between 100 and 900".to_string(),
            ));
        }
        if self.font_size_ratio <= 0.0 || self.font_size_ratio > 0.25 {
            return Err(SchemaError::Validation(
                "font_size_ratio out of bounds".to_string(),
            ));
        }
        if !(1..=12).contains(&self.max_words_per_line) || !(1..=4).contains(&self.max_lines) {
            return Err(SchemaError::Validation(
                "invalid max_words_per_line or max_lines".to_string(),
            ));
        }
        if !(0.0..=1.0).contains(&self.position.x) || !(0.0..=1.0).contains(&self.position.y) {
            return Err(SchemaError::Validation(
                "position coordinates must be in [0, 1]".to_string(),
            ));
        }
        validate_hex_color("colors.base", &self.colors.base)?;
        validate_hex_color("colors.active_word", &self.colors.active_word)?;
        if let Some(c) = &self.colors.active_bg {
            validate_hex_color("colors.active_bg", c)?;
        }
        if let Some(c) = &self.colors.stroke {
            validate_hex_color("colors.stroke", c)?;
        }
        if let Some(c) = &self.colors.shadow {
            validate_hex_color("colors.shadow", c)?;
        }
        validate_hex_color("bilingual.secondary_color", &self.bilingual.secondary_color)?;
        Ok(())
    }
}

fn validate_hex_color(field: &str, value: &str) -> Result<(), SchemaError> {
    let hex = value
        .strip_prefix('#')
        .ok_or_else(|| SchemaError::Validation(format!("{field} must start with '#': {value}")))?;
    let valid_len = hex.len() == 6 || hex.len() == 8;
    if !valid_len || !hex.chars().all(|c| c.is_ascii_hexdigit()) {
        return Err(SchemaError::Validation(format!(
            "{field} must be #RRGGBB or #RRGGBBAA: {value}"
        )));
    }
    Ok(())
}

fn format_srt_time(ms: u64) -> String {
    let hours = ms / 3_600_000;
    let minutes = (ms % 3_600_000) / 60_000;
    let seconds = (ms % 60_000) / 1_000;
    let millis = ms % 1_000;
    format!("{hours:02}:{minutes:02}:{seconds:02},{millis:03}")
}

fn format_ass_time(ms: u64) -> String {
    let hours = ms / 3_600_000;
    let minutes = (ms % 3_600_000) / 60_000;
    let seconds = (ms % 60_000) / 1_000;
    let centis = (ms % 1_000) / 10;
    format!("{hours}:{minutes:02}:{seconds:02}.{centis:02}")
}

fn hex_to_ass_color(hex: &str) -> String {
    let clean = hex.trim_start_matches('#');
    let r = &clean[0..2];
    let g = &clean[2..4];
    let b = &clean[4..6];
    format!("&H00{b}{g}{r}")
}

/// Export active (non-deleted) transcript words to UTF-8 SRT.
pub fn export_srt(transcript: &Transcript) -> String {
    let mut out = String::new();
    let mut cue_idx = 1usize;

    for seg in &transcript.segments {
        let active: Vec<&WordToken> = seg.words.iter().filter(|w| !w.deleted).collect();
        if active.is_empty() {
            continue;
        }
        let start = active.first().map(|w| w.start_ms).unwrap_or(seg.start_ms);
        let end = active.last().map(|w| w.end_ms).unwrap_or(seg.end_ms);
        let line = active
            .iter()
            .map(|w| w.text.as_str())
            .collect::<Vec<_>>()
            .join(" ");

        let _ = writeln!(
            out,
            "{cue_idx}\n{} --> {}\n{line}\n",
            format_srt_time(start),
            format_srt_time(end)
        );
        cue_idx += 1;
    }

    out
}

/// Export active transcript words to UTF-8 ASS with word-level karaoke tags (`\k`).
pub fn export_ass(transcript: &Transcript, template: &CaptionTemplate, canvas: &Canvas) -> String {
    let font_size = (canvas.height as f64 * template.font_size_ratio).round() as u32;
    let primary = hex_to_ass_color(&template.colors.active_word);
    let secondary = hex_to_ass_color(&template.colors.base);
    let outline = template
        .colors
        .stroke
        .as_deref()
        .map(hex_to_ass_color)
        .unwrap_or_else(|| "&H00000000".to_string());
    let outline_px = (font_size as f64 * template.colors.stroke_width_ratio).round() as u32;
    let alignment = match template.position.anchor {
        PositionAnchor::TopCenter => 8,
        PositionAnchor::Center => 5,
        PositionAnchor::BottomCenter => 2,
    };
    let bold = if template.font_weight >= 700 { -1 } else { 0 };

    let mut out = String::new();
    let _ = writeln!(out, "[Script Info]");
    let _ = writeln!(out, "ScriptType: v4.00+");
    let _ = writeln!(out, "PlayResX: {}", canvas.width);
    let _ = writeln!(out, "PlayResY: {}", canvas.height);
    let _ = writeln!(out, "WrapStyle: 0\n");
    let _ = writeln!(out, "[V4+ Styles]");
    let _ = writeln!(
        out,
        "Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding"
    );
    let _ = writeln!(
        out,
        "Style: Default,{},{font_size},{primary},{secondary},{outline},&H80000000,{bold},0,0,0,100,100,0,0,1,{outline_px},2,{alignment},40,40,60,1\n",
        template.font_family
    );
    let _ = writeln!(out, "[Events]");
    let _ = writeln!(
        out,
        "Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text"
    );

    for seg in &transcript.segments {
        let active: Vec<&WordToken> = seg.words.iter().filter(|w| !w.deleted).collect();
        if active.is_empty() {
            continue;
        }
        let start = active.first().map(|w| w.start_ms).unwrap_or(seg.start_ms);
        let end = active.last().map(|w| w.end_ms).unwrap_or(seg.end_ms);
        let mut karaoke = String::new();
        for w in &active {
            let dur_cs = ((w.end_ms.saturating_sub(w.start_ms)) / 10).max(1);
            let txt = if template.uppercase {
                w.text.to_uppercase()
            } else {
                w.text.clone()
            };
            let _ = write!(karaoke, "{{\\k{dur_cs}}}{txt} ");
        }
        let _ = writeln!(
            out,
            "Dialogue: 0,{},{},Default,,0,0,0,,{}",
            format_ass_time(start),
            format_ass_time(end),
            karaoke.trim_end()
        );
    }

    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_multilingual_transcript() -> Transcript {
        Transcript {
            language: Language::Lv,
            model_id: "whisper-large-v3-lv-late-cv19".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: Some("Speaker 1".to_string()),
                start_ms: 0,
                end_ms: 2000,
                words: vec![
                    WordToken {
                        id: "w1".to_string(),
                        text: "Sveiki,".to_string(),
                        start_ms: 0,
                        end_ms: 500,
                        confidence: 0.98,
                        deleted: false,
                        is_filler: false,
                        emphasis: true,
                    },
                    WordToken {
                        id: "w2".to_string(),
                        text: "mēs".to_string(),
                        start_ms: 500,
                        end_ms: 900,
                        confidence: 0.95,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                    WordToken {
                        id: "w3".to_string(),
                        text: "ēē".to_string(),
                        start_ms: 900,
                        end_ms: 1100,
                        confidence: 0.80,
                        deleted: true,
                        is_filler: true,
                        emphasis: false,
                    },
                    WordToken {
                        id: "w4".to_string(),
                        text: "sākam!".to_string(),
                        start_ms: 1100,
                        end_ms: 1600,
                        confidence: 0.97,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                    WordToken {
                        id: "w5".to_string(),
                        text: "Привет".to_string(),
                        start_ms: 1600,
                        end_ms: 2000,
                        confidence: 0.96,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                ],
            }],
        }
    }

    #[test]
    fn project_round_trip_and_validation() {
        let mut project = Project::new("LV Reel", Language::Lv);
        project.transcript = sample_multilingual_transcript();
        project.validate().expect("project should be valid");

        let json = serde_json::to_string_pretty(&project).unwrap();
        let parsed: Project = serde_json::from_str(&json).unwrap();
        assert_eq!(parsed, project);
    }

    #[test]
    fn invalid_template_rejected() {
        let bad = CaptionTemplate {
            schema_version: "1.0.0".to_string(),
            id: "BAD ID!".to_string(),
            name: "Bad".to_string(),
            description: String::new(),
            font_family: "Inter".to_string(),
            font_weight: 700,
            font_size_ratio: 0.05,
            uppercase: false,
            max_words_per_line: 3,
            max_lines: 2,
            position: TemplatePosition {
                x: 0.5,
                y: 0.7,
                anchor: PositionAnchor::Center,
            },
            z_layer: ZLayer::Foreground,
            colors: TemplateColors {
                base: "#FFFFFF".to_string(),
                active_word: "#FFE600".to_string(),
                active_bg: None,
                stroke: None,
                stroke_width_ratio: 0.0,
                shadow: None,
            },
            animation: TemplateAnimation {
                anim_type: AnimationType::Pop,
                duration_ms: 120,
                easing: EasingCurve::EaseOutBack,
                active_scale: 1.15,
            },
            emoji_triggers: BTreeMap::new(),
            bilingual: BilingualStyle {
                enabled: false,
                secondary_scale: 0.7,
                secondary_color: "#CCCCCC".to_string(),
                gap_ratio: 0.15,
            },
        };
        assert!(bad.validate().is_err());
    }

    #[test]
    fn srt_and_ass_preserve_latvian_cyrillic_and_skip_deleted() {
        let transcript = sample_multilingual_transcript();
        let srt = export_srt(&transcript);
        assert!(srt.contains("Sveiki, mēs sākam! Привет"));
        assert!(!srt.contains("ēē"));
        assert!(srt.contains("00:00:00,000 --> 00:00:02,000"));

        let tpl: CaptionTemplate =
            serde_json::from_str(include_str!("../../../templates/hormozi-pop.ocaptpl.json"))
                .unwrap();
        tpl.validate().unwrap();
        let ass = export_ass(&transcript, &tpl, &Canvas::default());
        assert!(ass.contains("{\\k50}SVEIKI,"));
        assert!(ass.contains("MĒS"));
        assert!(ass.contains("SĀKAM!"));
        assert!(ass.contains("ПРИВЕТ"));
        assert!(!ass.contains("ĒĒ"));
    }
}
