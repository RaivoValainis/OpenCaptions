pub mod shaders;

use ocap_ai::FaceSample;
use ocap_schema::{Canvas, CaptionTemplate, EasingCurve, Keyframe, Transcript, ZLayer};
use ocap_timeline::TimeRange;
use serde::{Deserialize, Serialize};
use std::process::Command;

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct EvaluatedWord {
    pub id: String,
    pub display_text: String,
    pub is_active: bool,
    pub is_spoken: bool,
    pub scale: f64,
    pub opacity: f64,
    pub emoji_suffix: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct EvaluatedCaptionFrame {
    pub time_ms: u64,
    pub lines: Vec<Vec<EvaluatedWord>>,
    pub active_word_index: Option<usize>,
    pub pos_x_px: f64,
    pub pos_y_px: f64,
    pub font_size_px: f64,
    pub z_layer: ZLayer,
    pub anim_progress: f64,
}

pub fn apply_easing(curve: EasingCurve, t: f64) -> f64 {
    let t = t.clamp(0.0, 1.0);
    match curve {
        EasingCurve::Linear => t,
        EasingCurve::EaseOutCubic => 1.0 - (1.0 - t).powi(3),
        EasingCurve::EaseOutBack => {
            let c1 = 1.70158;
            let c3 = c1 + 1.0;
            1.0 + c3 * (t - 1.0).powi(3) + c1 * (t - 1.0).powi(2)
        }
        EasingCurve::Spring => 1.0 - (-6.0 * t).exp() * (t * std::f64::consts::PI * 2.5).cos(),
    }
}

/// Evaluate the declarative viral caption frame at `time_ms` for any renderer (wgpu/Skia/ASS).
pub fn evaluate_caption_frame(
    template: &CaptionTemplate,
    transcript: &Transcript,
    time_ms: u64,
    canvas: &Canvas,
) -> Option<EvaluatedCaptionFrame> {
    let seg = transcript.segments.iter().find(|s| {
        let active: Vec<_> = s.words.iter().filter(|w| !w.deleted).collect();
        if active.is_empty() {
            return false;
        }
        let start = active.first().map(|w| w.start_ms).unwrap_or(s.start_ms);
        let end = active.last().map(|w| w.end_ms).unwrap_or(s.end_ms);
        time_ms >= start && time_ms <= end
    })?;

    let active_words: Vec<_> = seg.words.iter().filter(|w| !w.deleted).collect();
    if active_words.is_empty() {
        return None;
    }

    let max_per_page = (template.max_words_per_line * template.max_lines).max(1);
    let current_idx = active_words
        .iter()
        .position(|w| time_ms >= w.start_ms && time_ms <= w.end_ms)
        .or_else(|| active_words.iter().rposition(|w| time_ms >= w.start_ms))
        .unwrap_or(0);

    let page_start = (current_idx / max_per_page) * max_per_page;
    let page_end = (page_start + max_per_page).min(active_words.len());
    let page_words = &active_words[page_start..page_end];
    let local_active = current_idx - page_start;

    let active_word = active_words[current_idx];
    let elapsed = time_ms.saturating_sub(active_word.start_ms) as f64;
    let raw_t = if template.animation.duration_ms == 0 {
        1.0
    } else {
        (elapsed / template.animation.duration_ms as f64).clamp(0.0, 1.0)
    };
    let eased = apply_easing(template.animation.easing, raw_t);

    let mut lines: Vec<Vec<EvaluatedWord>> = Vec::new();
    for chunk in page_words.chunks(template.max_words_per_line.max(1)) {
        let mut line = Vec::with_capacity(chunk.len());
        for w in chunk {
            let global_page_idx = line.len() + lines.iter().map(|l| l.len()).sum::<usize>();
            let is_active = global_page_idx == local_active;
            let is_spoken = time_ms >= w.start_ms;
            let clean_key = w
                .text
                .trim_matches(|c: char| !c.is_alphanumeric())
                .to_lowercase();
            let emoji_suffix = template.emoji_triggers.get(&clean_key).cloned();
            let display_text = if template.uppercase {
                w.text.to_uppercase()
            } else {
                w.text.clone()
            };
            let scale = if is_active {
                1.0 + (template.animation.active_scale - 1.0) * eased
            } else {
                1.0
            };
            line.push(EvaluatedWord {
                id: w.id.clone(),
                display_text,
                is_active,
                is_spoken,
                scale,
                opacity: if is_spoken { 1.0 } else { 0.85 },
                emoji_suffix,
            });
        }
        lines.push(line);
    }

    Some(EvaluatedCaptionFrame {
        time_ms,
        lines,
        active_word_index: Some(local_active),
        pos_x_px: canvas.width as f64 * template.position.x,
        pos_y_px: canvas.height as f64 * template.position.y,
        font_size_px: canvas.height as f64 * template.font_size_ratio,
        z_layer: template.z_layer,
        anim_progress: eased,
    })
}

/// Generate smooth auto-zoom punch-in keyframes anchored to the speaker's eye coordinates.
pub fn generate_auto_zoom_keyframes(
    face_samples: &[FaceSample],
    emphasis_times_ms: &[u64],
    intensity: f64,
) -> Vec<Keyframe> {
    let clamped = intensity.clamp(0.0, 1.0);
    let target_scale = 1.0 + clamped * 0.35;
    let mut keyframes = vec![Keyframe {
        time_ms: 0,
        scale: 1.0,
        pan_x: 0.0,
        pan_y: 0.0,
        opacity: 1.0,
        easing: "ease_out_cubic".to_string(),
    }];

    for (idx, &t) in emphasis_times_ms.iter().enumerate() {
        let zoomed = idx % 2 == 0;
        let sample = face_samples.iter().min_by_key(|s| s.time_ms.abs_diff(t));
        let (pan_x, pan_y) = if let (true, Some(s)) = (zoomed, sample) {
            (
                (0.5 - s.eye_center_x) * clamped,
                (0.33 - s.eye_center_y) * clamped,
            )
        } else {
            (0.0, 0.0)
        };
        keyframes.push(Keyframe {
            time_ms: t,
            scale: if zoomed { target_scale } else { 1.0 },
            pan_x,
            pan_y,
            opacity: 1.0,
            easing: "ease_out_cubic".to_string(),
        });
    }

    keyframes
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TargetPlatform {
    Ios,
    Ipados,
    Macos,
    Android,
    Windows,
    Linux,
}

impl TargetPlatform {
    pub fn preferred_h264_encoder(self) -> &'static str {
        match self {
            TargetPlatform::Ios | TargetPlatform::Ipados | TargetPlatform::Macos => {
                "h264_videotoolbox"
            }
            TargetPlatform::Android => "h264_mediacodec",
            TargetPlatform::Windows => "h264_nvenc",
            TargetPlatform::Linux => "libx264",
        }
    }
}

fn escape_ffmpeg_filter_path(path: &str) -> String {
    path.replace('\\', "/").replace(':', "\\:")
}

/// Build an FFmpeg `filter_complex` pipeline performing non-destructive ripple cuts,
/// audio micro-crossfades, optional denoising (`afftdn`), ASS caption burn-in, and `-14 LUFS` loudness.
pub fn build_ripple_filter_complex(
    active_ranges: &[TimeRange],
    crossfade_ms: u64,
    ass_path: Option<&str>,
    target_lufs: Option<f64>,
    denoise: bool,
) -> String {
    let mut parts = Vec::new();
    let v_out: String;
    let mut a_out: String;

    if active_ranges.is_empty() {
        v_out = "0:v".to_string();
        a_out = "0:a".to_string();
    } else if active_ranges.len() == 1 {
        let r = active_ranges[0];
        let s = r.start_ms as f64 / 1000.0;
        let e = r.end_ms as f64 / 1000.0;
        parts.push(format!("[0:v]trim={s:.3}:{e:.3},setpts=PTS-STARTPTS[vcat]"));
        parts.push(format!(
            "[0:a]atrim={s:.3}:{e:.3},asetpts=PTS-STARTPTS[acat]"
        ));
        v_out = "[vcat]".to_string();
        a_out = "[acat]".to_string();
    } else {
        let mut concat_v = String::new();
        for (i, r) in active_ranges.iter().enumerate() {
            let s = r.start_ms as f64 / 1000.0;
            let e = r.end_ms as f64 / 1000.0;
            parts.push(format!("[0:v]trim={s:.3}:{e:.3},setpts=PTS-STARTPTS[v{i}]"));
            parts.push(format!(
                "[0:a]atrim={s:.3}:{e:.3},asetpts=PTS-STARTPTS[a{i}]"
            ));
            concat_v.push_str(&format!("[v{i}]"));
        }
        parts.push(format!(
            "{concat_v}concat=n={}:v=1:a=0[vcat]",
            active_ranges.len()
        ));

        let xfade_s = (crossfade_ms as f64 / 1000.0).max(0.005);
        let mut prev_a = "a0".to_string();
        for i in 1..active_ranges.len() {
            let out_label = if i + 1 == active_ranges.len() {
                "acat".to_string()
            } else {
                format!("ax{i}")
            };
            parts.push(format!(
                "[{prev_a}][a{i}]acrossfade=d={xfade_s:.3}:c1=tri:c2=tri[{out_label}]"
            ));
            prev_a = out_label;
        }
        v_out = "[vcat]".to_string();
        a_out = "[acat]".to_string();
    }

    let mut v_filters = Vec::new();
    if let Some(ass) = ass_path {
        v_filters.push(format!("ass='{}'", escape_ffmpeg_filter_path(ass)));
    }
    let v_final = if v_filters.is_empty() {
        v_out
    } else {
        parts.push(format!("{v_out}{}[vout]", v_filters.join(",")));
        "[vout]".to_string()
    };

    if denoise {
        parts.push(format!("{a_out}afftdn=nf=-25[adn]"));
        a_out = "[adn]".to_string();
    }
    if let Some(lufs) = target_lufs {
        parts.push(format!("{a_out}loudnorm=I={lufs:.1}:TP=-1.5:LRA=11[aout]"));
        a_out = "[aout]".to_string();
    } else if a_out != "[aout]" && a_out != "0:a" {
        parts.push(format!("{a_out}anull[aout]"));
        a_out = "[aout]".to_string();
    }

    // Ensure labels exist for caller reference via trailing map comment? Keep pure FFmpeg syntax.
    let _ = (v_final, a_out);
    parts.join(";")
}

/// Build an FFmpeg command argument list with platform hardware encoder & optional ASS burn-in.
pub fn build_ffmpeg_export_args(
    input_path: &str,
    output_path: &str,
    ass_path: Option<&str>,
    platform: TargetPlatform,
    target_lufs: Option<f64>,
) -> Vec<String> {
    let mut args = vec!["-y".to_string(), "-i".to_string(), input_path.to_string()];
    if let Some(ass) = ass_path {
        args.push("-vf".to_string());
        args.push(format!("ass='{}'", escape_ffmpeg_filter_path(ass)));
    }
    if let Some(lufs) = target_lufs {
        args.push("-af".to_string());
        args.push(format!("loudnorm=I={lufs:.1}:TP=-1.5:LRA=11"));
    }
    args.push("-c:v".to_string());
    args.push(platform.preferred_h264_encoder().to_string());
    args.push("-c:a".to_string());
    args.push("aac".to_string());
    args.push("-movflags".to_string());
    args.push("+faststart".to_string());
    args.push(output_path.to_string());
    args
}

/// Execute FFmpeg using software `libx264` fallback to reliably export on any CI/desktop machine.
pub fn execute_ffmpeg_export(
    input_path: &str,
    output_path: &str,
    ass_path: Option<&str>,
    target_lufs: Option<f64>,
    denoise: bool,
) -> Result<(), String> {
    let mut args = vec!["-y".to_string(), "-i".to_string(), input_path.to_string()];
    if let Some(ass) = ass_path {
        args.push("-vf".to_string());
        args.push(format!("ass='{}'", escape_ffmpeg_filter_path(ass)));
    }
    let mut a_filters = Vec::new();
    if denoise {
        a_filters.push("afftdn=nf=-25".to_string());
    }
    if let Some(lufs) = target_lufs {
        a_filters.push(format!("loudnorm=I={lufs:.1}:TP=-1.5:LRA=11"));
    }
    if !a_filters.is_empty() {
        args.push("-af".to_string());
        args.push(a_filters.join(","));
    }
    args.extend([
        "-c:v".to_string(),
        "libx264".to_string(),
        "-pix_fmt".to_string(),
        "yuv420p".to_string(),
        "-c:a".to_string(),
        "aac".to_string(),
        "-movflags".to_string(),
        "+faststart".to_string(),
        output_path.to_string(),
    ]);

    let output = Command::new("ffmpeg")
        .args(&args)
        .output()
        .map_err(|e| format!("failed to spawn ffmpeg: {e}"))?;
    if !output.status.success() {
        return Err(format!(
            "ffmpeg export failed: {}",
            String::from_utf8_lossy(&output.stderr)
        ));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use ocap_schema::{Language, TranscriptSegment, WordToken};

    #[test]
    fn evaluates_hormozi_frame_with_emoji_and_uppercase() {
        let tpl: CaptionTemplate =
            serde_json::from_str(include_str!("../../../templates/hormozi-pop.ocaptpl.json"))
                .unwrap();
        let transcript = Transcript {
            language: Language::Lv,
            model_id: "lv".to_string(),
            segments: vec![TranscriptSegment {
                id: "s1".to_string(),
                speaker: None,
                start_ms: 0,
                end_ms: 1500,
                words: vec![
                    WordToken {
                        id: "w1".to_string(),
                        text: "ļoti".to_string(),
                        start_ms: 0,
                        end_ms: 500,
                        confidence: 0.99,
                        deleted: false,
                        is_filler: false,
                        emphasis: false,
                    },
                    WordToken {
                        id: "w2".to_string(),
                        text: "ātri".to_string(),
                        start_ms: 500,
                        end_ms: 1000,
                        confidence: 0.99,
                        deleted: false,
                        is_filler: false,
                        emphasis: true,
                    },
                ],
            }],
        };

        let frame = evaluate_caption_frame(&tpl, &transcript, 640, &Canvas::default()).unwrap();
        assert_eq!(frame.active_word_index, Some(1));
        assert_eq!(frame.z_layer, ZLayer::Foreground);
        let active = &frame.lines[0][1];
        assert_eq!(active.display_text, "ĀTRI");
        assert_eq!(active.emoji_suffix.as_deref(), Some("⚡"));
        assert!(active.scale > 1.0);
    }

    #[test]
    fn auto_zoom_and_ffmpeg_builder() {
        let samples = vec![FaceSample {
            time_ms: 1000,
            eye_center_x: 0.55,
            eye_center_y: 0.40,
            face_height_ratio: 0.35,
        }];
        let kfs = generate_auto_zoom_keyframes(&samples, &[1000, 3000], 0.5);
        assert_eq!(kfs.len(), 3);
        assert!(kfs[1].scale > 1.1);
        assert_eq!(kfs[2].scale, 1.0);

        let args = build_ffmpeg_export_args(
            "in.mp4",
            "out.mp4",
            Some("subs.ass"),
            TargetPlatform::Ios,
            Some(-14.0),
        );
        assert!(args.contains(&"h264_videotoolbox".to_string()));
        assert!(args.iter().any(|a| a.contains("subs.ass")));
        assert!(args.iter().any(|a| a.contains("loudnorm=I=-14.0")));
    }

    #[test]
    fn ripple_filter_complex_handles_multi_range_crossfade_and_magic() {
        let fc = build_ripple_filter_complex(
            &[
                TimeRange {
                    start_ms: 0,
                    end_ms: 1200,
                },
                TimeRange {
                    start_ms: 1800,
                    end_ms: 3500,
                },
            ],
            20,
            Some(r"C:\tmp\subs.ass"),
            Some(-14.0),
            true,
        );
        assert!(fc.contains("trim=0.000:1.200"));
        assert!(fc.contains("trim=1.800:3.500"));
        assert!(fc.contains("acrossfade=d=0.020"));
        assert!(fc.contains("afftdn=nf=-25"));
        assert!(fc.contains("loudnorm=I=-14.0"));
        assert!(fc.contains("ass='C\\:/tmp/subs.ass'"));
    }
}
