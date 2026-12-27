//! Audio extraction (`ffmpeg`), pure-Rust 16 kHz mono PCM16 WAV codec,
//! and built-in offline `EnergyVad` for silence trimming before ONNX Silero VAD runs.

use crate::{AiError, VadEngine};
use ocap_timeline::TimeRange;
use std::fs::File;
use std::io::{Read, Write};
use std::path::Path;
use std::process::Command;

pub const SAMPLE_RATE_HZ: u32 = 16_000;

/// Extract 16 kHz mono PCM16 WAV from any media file via `ffmpeg`.
pub fn extract_audio_16k_mono(input_media: &Path, output_wav: &Path) -> Result<(), AiError> {
    if let Some(parent) = output_wav.parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent)?;
        }
    }
    let output = Command::new("ffmpeg")
        .args([
            "-y",
            "-i",
            input_media
                .to_str()
                .ok_or_else(|| AiError::Inference("invalid UTF-8 input path".to_string()))?,
            "-vn",
            "-ac",
            "1",
            "-ar",
            "16000",
            "-c:a",
            "pcm_s16le",
            output_wav
                .to_str()
                .ok_or_else(|| AiError::Inference("invalid UTF-8 output path".to_string()))?,
        ])
        .output()?;

    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(AiError::Inference(format!("ffmpeg failed: {stderr}")));
    }
    Ok(())
}

/// Write normalized `f32` samples (`-1.0..=1.0`) as a 16 kHz mono PCM16 WAV file.
pub fn write_wav_16k_mono_f32(path: &Path, samples: &[f32]) -> Result<(), AiError> {
    let data_bytes = (samples.len() * 2) as u32;
    let riff_size = 36u32.saturating_add(data_bytes);
    let mut f = File::create(path)?;

    f.write_all(b"RIFF")?;
    f.write_all(&riff_size.to_le_bytes())?;
    f.write_all(b"WAVE")?;

    // fmt chunk
    f.write_all(b"fmt ")?;
    f.write_all(&16u32.to_le_bytes())?;
    f.write_all(&1u16.to_le_bytes())?; // PCM
    f.write_all(&1u16.to_le_bytes())?; // mono
    f.write_all(&SAMPLE_RATE_HZ.to_le_bytes())?;
    f.write_all(&(SAMPLE_RATE_HZ * 2).to_le_bytes())?; // byte rate
    f.write_all(&2u16.to_le_bytes())?; // block align
    f.write_all(&16u16.to_le_bytes())?; // bits per sample

    // data chunk
    f.write_all(b"data")?;
    f.write_all(&data_bytes.to_le_bytes())?;
    for &s in samples {
        let clamped = s.clamp(-1.0, 1.0);
        let pcm = (clamped * i16::MAX as f32).round() as i16;
        f.write_all(&pcm.to_le_bytes())?;
    }
    f.flush()?;
    Ok(())
}

/// Read a 16 kHz mono PCM16 RIFF/WAVE file into normalized `f32` samples.
pub fn read_wav_16k_mono_f32(path: &Path) -> Result<Vec<f32>, AiError> {
    let mut bytes = Vec::new();
    File::open(path)?.read_to_end(&mut bytes)?;

    if bytes.len() < 44 || &bytes[0..4] != b"RIFF" || &bytes[8..12] != b"WAVE" {
        return Err(AiError::Inference("not a valid RIFF/WAVE file".to_string()));
    }

    let mut pos = 12usize;
    let mut fmt_valid = false;
    let mut data_slice: Option<&[u8]> = None;

    while pos + 8 <= bytes.len() {
        let chunk_id = &bytes[pos..pos + 4];
        let chunk_len = u32::from_le_bytes([
            bytes[pos + 4],
            bytes[pos + 5],
            bytes[pos + 6],
            bytes[pos + 7],
        ]) as usize;
        pos += 8;
        if pos + chunk_len > bytes.len() {
            return Err(AiError::Inference("truncated WAV chunk".to_string()));
        }
        let chunk_data = &bytes[pos..pos + chunk_len];
        match chunk_id {
            b"fmt " => {
                if chunk_len < 16 {
                    return Err(AiError::Inference("invalid fmt chunk size".to_string()));
                }
                let audio_fmt = u16::from_le_bytes([chunk_data[0], chunk_data[1]]);
                let channels = u16::from_le_bytes([chunk_data[2], chunk_data[3]]);
                let sample_rate = u32::from_le_bytes([
                    chunk_data[4],
                    chunk_data[5],
                    chunk_data[6],
                    chunk_data[7],
                ]);
                let bits = u16::from_le_bytes([chunk_data[14], chunk_data[15]]);
                if audio_fmt != 1 || channels != 1 || sample_rate != SAMPLE_RATE_HZ || bits != 16 {
                    return Err(AiError::Inference(format!(
                        "expected 16kHz mono PCM16 WAV (got fmt={audio_fmt}, ch={channels}, sr={sample_rate}, bits={bits})"
                    )));
                }
                fmt_valid = true;
            }
            b"data" => {
                data_slice = Some(chunk_data);
            }
            _ => {}
        }
        pos += chunk_len + (chunk_len % 2);
    }

    if !fmt_valid {
        return Err(AiError::Inference("missing fmt chunk in WAV".to_string()));
    }
    let data =
        data_slice.ok_or_else(|| AiError::Inference("missing data chunk in WAV".to_string()))?;

    let mut out = Vec::with_capacity(data.len() / 2);
    for pair in data.as_chunks::<2>().0 {
        let sample = i16::from_le_bytes(*pair);
        out.push(sample as f32 / i16::MAX as f32);
    }
    Ok(out)
}

#[derive(Debug, Clone, Copy)]
pub struct EnergyVad {
    pub threshold_rms: f32,
    pub frame_ms: u64,
    pub min_speech_ms: u64,
    pub min_silence_ms: u64,
}

impl Default for EnergyVad {
    fn default() -> Self {
        Self {
            threshold_rms: 0.025,
            frame_ms: 30,
            min_speech_ms: 90,
            min_silence_ms: 150,
        }
    }
}

impl VadEngine for EnergyVad {
    fn detect_speech(&self, pcm_16k: &[f32]) -> Result<Vec<TimeRange>, AiError> {
        let frame_samples = ((SAMPLE_RATE_HZ as u64 * self.frame_ms.max(1)) / 1000) as usize;
        if pcm_16k.is_empty() || frame_samples == 0 {
            return Ok(Vec::new());
        }

        let mut active_frames = Vec::new();
        for chunk in pcm_16k.chunks(frame_samples) {
            let energy: f32 = chunk.iter().map(|s| s * s).sum();
            let rms = (energy / chunk.len() as f32).sqrt();
            active_frames.push(rms >= self.threshold_rms);
        }

        let mut segments: Vec<TimeRange> = Vec::new();
        let mut start_frame: Option<usize> = None;

        for (idx, &is_speech) in active_frames.iter().enumerate() {
            match (start_frame, is_speech) {
                (None, true) => start_frame = Some(idx),
                (Some(start), false) => {
                    let start_ms = start as u64 * self.frame_ms;
                    let end_ms = idx as u64 * self.frame_ms;
                    if end_ms.saturating_sub(start_ms) >= self.min_speech_ms {
                        if let Some(last) = segments.last_mut() {
                            if start_ms.saturating_sub(last.end_ms) < self.min_silence_ms {
                                last.end_ms = end_ms;
                                start_frame = None;
                                continue;
                            }
                        }
                        segments.push(TimeRange { start_ms, end_ms });
                    }
                    start_frame = None;
                }
                _ => {}
            }
        }

        if let Some(start) = start_frame {
            let start_ms = start as u64 * self.frame_ms;
            let end_ms = (active_frames.len() as u64) * self.frame_ms;
            if end_ms.saturating_sub(start_ms) >= self.min_speech_ms {
                if let Some(last) = segments.last_mut() {
                    if start_ms.saturating_sub(last.end_ms) < self.min_silence_ms {
                        last.end_ms = end_ms;
                    } else {
                        segments.push(TimeRange { start_ms, end_ms });
                    }
                } else {
                    segments.push(TimeRange { start_ms, end_ms });
                }
            }
        }

        Ok(segments)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use ocap_timeline::trim_silences;

    #[test]
    fn wav_16k_mono_round_trip() {
        let path = std::env::temp_dir().join(format!(
            "ocap_wav_test_{}.wav",
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        let samples: Vec<f32> = (0..1600)
            .map(|i| ((i as f32 * 0.1).sin() * 0.5).clamp(-1.0, 1.0))
            .collect();
        write_wav_16k_mono_f32(&path, &samples).unwrap();
        let read_back = read_wav_16k_mono_f32(&path).unwrap();
        let _ = std::fs::remove_file(&path);

        assert_eq!(read_back.len(), samples.len());
        for (a, b) in samples.iter().zip(read_back.iter()) {
            assert!((a - b).abs() < 0.001);
        }
    }

    #[test]
    fn energy_vad_detects_two_speech_bursts_and_trims() {
        // 0.0..0.5s silence, 0.5..1.1s speech, 1.1..2.1s silence, 2.1..2.7s speech, 2.7..3.0s silence
        let total = 16_000 * 3;
        let mut pcm = vec![0.0f32; total];
        for (i, s) in pcm.iter_mut().enumerate() {
            let t = i as f32 / 16_000.0;
            if (0.5..1.1).contains(&t) || (2.1..2.7).contains(&t) {
                *s = (t * 440.0 * std::f32::consts::TAU).sin() * 0.4;
            }
        }
        let vad = EnergyVad::default();
        let detected = vad.detect_speech(&pcm).unwrap();
        assert_eq!(detected.len(), 2);
        let trimmed = trim_silences(&detected, 450, 80, 3000);
        assert_eq!(trimmed.len(), 2);
        assert!(trimmed[0].start_ms <= 500 && trimmed[0].end_ms >= 1100);
        assert!(trimmed[1].start_ms <= 2100 && trimmed[1].end_ms >= 2700);
    }
}
