//! Pure-Rust offline audio DSP: gentle spectral-envelope noise gate and
//! RMS loudness normalization targeting `-14.0 LUFS` with a soft peak limiter.

use crate::{AiError, AudioDenoiser};

#[derive(Debug, Clone, Copy)]
pub struct SoftGateDenoiser {
    /// Gate opens smoothly above this frame RMS.
    pub threshold_rms: f32,
    /// Attenuation factor applied to quiet frames (0.0 = mute, 0.1 = -20 dB).
    pub floor_gain: f32,
    /// Frame size in samples at 48 kHz (default 480 = 10 ms).
    pub frame_len: usize,
}

impl Default for SoftGateDenoiser {
    fn default() -> Self {
        Self {
            threshold_rms: 0.02,
            floor_gain: 0.08,
            frame_len: 480,
        }
    }
}

/// Apply a smooth envelope noise gate across PCM samples.
pub fn denoise_pcm_soft_gate(pcm: &[f32], cfg: SoftGateDenoiser) -> Vec<f32> {
    if pcm.is_empty() || cfg.frame_len == 0 {
        return Vec::new();
    }
    let mut out = Vec::with_capacity(pcm.len());
    let mut smoothed_gain = 1.0f32;
    let attack = 0.65f32;
    let release = 0.18f32;

    for chunk in pcm.chunks(cfg.frame_len) {
        let energy: f32 = chunk.iter().map(|s| s * s).sum();
        let rms = (energy / chunk.len() as f32).sqrt();
        let target_gain = if rms >= cfg.threshold_rms {
            1.0
        } else {
            let ratio = (rms / cfg.threshold_rms.max(1e-6)).clamp(0.0, 1.0);
            cfg.floor_gain + (1.0 - cfg.floor_gain) * ratio * ratio
        };
        let coeff = if target_gain > smoothed_gain {
            attack
        } else {
            release
        };
        smoothed_gain += coeff * (target_gain - smoothed_gain);
        for &s in chunk {
            out.push((s * smoothed_gain).clamp(-1.0, 1.0));
        }
    }
    out
}

/// Normalize approximate integrated loudness (RMS proxy) to `target_lufs`
/// (e.g. `-14.0`) with a smooth soft-clip limiter ceiling at `-1.0 dBFS` (`0.891`).
pub fn normalize_lufs(pcm: &[f32], target_lufs: f32) -> Vec<f32> {
    if pcm.is_empty() {
        return Vec::new();
    }
    let energy: f32 = pcm.iter().map(|s| s * s).sum();
    let rms = (energy / pcm.len() as f32).sqrt();
    if rms < 1e-6 {
        return pcm.to_vec();
    }
    let current_db = 20.0 * rms.log10();
    let gain_db = (target_lufs - current_db).clamp(-24.0, 24.0);
    let gain = 10.0f32.powf(gain_db / 20.0);
    let ceiling = 0.891f32; // -1.0 dBFS

    pcm.iter()
        .map(|&s| {
            let scaled = s * gain;
            if scaled.abs() <= ceiling {
                scaled
            } else {
                ceiling * (scaled / ceiling).tanh()
            }
        })
        .collect()
}

impl AudioDenoiser for SoftGateDenoiser {
    fn denoise_pcm(&self, pcm_48k: &[f32]) -> Result<Vec<f32>, AiError> {
        let gated = denoise_pcm_soft_gate(pcm_48k, *self);
        Ok(normalize_lufs(&gated, -14.0))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn soft_gate_reduces_noise_floor_and_preserves_speech() {
        let mut pcm = Vec::with_capacity(480 * 40);
        // 20 frames quiet hiss (0.005)
        for i in 0..(480 * 20) {
            pcm.push((i as f32 * 0.7).sin() * 0.005);
        }
        // 20 frames speech (0.35)
        for i in 0..(480 * 20) {
            pcm.push((i as f32 * 0.08).sin() * 0.35);
        }
        let denoised = denoise_pcm_soft_gate(&pcm, SoftGateDenoiser::default());
        let quiet_rms = (denoised[480 * 10..480 * 18]
            .iter()
            .map(|s| s * s)
            .sum::<f32>()
            / (480 * 8) as f32)
            .sqrt();
        let speech_rms = (denoised[480 * 25..480 * 38]
            .iter()
            .map(|s| s * s)
            .sum::<f32>()
            / (480 * 13) as f32)
            .sqrt();
        assert!(
            quiet_rms < 0.001,
            "expected attenuated noise, got {quiet_rms}"
        );
        assert!(
            speech_rms > 0.2,
            "expected speech preserved, got {speech_rms}"
        );
    }

    #[test]
    fn normalize_lufs_converges_without_clipping() {
        let pcm: Vec<f32> = (0..4800).map(|i| (i as f32 * 0.05).sin() * 0.05).collect();
        let out = normalize_lufs(&pcm, -14.0);
        assert!(out.iter().all(|s| s.abs() <= 0.99));
        let rms = (out.iter().map(|s| s * s).sum::<f32>() / out.len() as f32).sqrt();
        let db = 20.0 * rms.log10();
        assert!((db - (-14.0)).abs() < 1.5, "got {db} dB");
    }
}
