# On-Device AI Models & Captions Magic Utilities

OpenCaptions ships with **zero cloud inference**, **zero Cloudflare R2 dependency**, **zero Hugging Face API tokens**, and **zero per-model terms gates**. Every model downloads directly from **ungated Hugging Face**, **GitHub Releases**, or **Google Storage** into local device storage on demand.

Only **two native inference runtimes** (`whisper.cpp` + `sherpa-onnx`, plus optional `llama.cpp` for TranslateGemma) are needed to run the entire v1 stack across all 6 OSes (**iOS, iPadOS, macOS, Android, Windows, Linux**).

---

## 1. Speech-to-Text (ASR) — v1 Focus Languages (`LV`, `EN`, `RU`)

> **Why specialist models?** Stock multilingual models (including vanilla Whisper Large v3, Parakeet v3, and Canary v2) score ~19–29% WER on Latvian and lag behind native SOTA on Russian. Selecting per-language specialists dramatically improves accuracy, speed, and word-level timing.

| Language | Model ID | Direct Ungated Source | Quant & Size | Accuracy & Strengths | Runtime |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Latvian (`lv`)** *(Primary)* | `whisper-large-v3-lv-late-cv19` | `AiLab-IMCS-UL/whisper-large-v3-lv-late-cv19` (Apache-2.0, HF) | GGML `Q4_K` (~850 MB); fallback `Q5_0` | **3.2–4.8% WER** clean (CV19), **12.8–19.2%** broadcast/spontaneous | `whisper.cpp` |
| **English (`en`)** | `parakeet-tdt-0.6b-v2` | `k2-fsa/sherpa-onnx` Releases (`asr-models`) | ONNX `INT8` (~480 MB) | **~5.6–6.0% WER**; **15–20× faster** than Whisper Turbo; native TDT word durations | `sherpa-onnx` |
| **English / EU (`en`)** *(Optional)* | `parakeet-tdt-0.6b-v3` | `k2-fsa/sherpa-onnx` Releases (`asr-models`) | ONNX `INT8` (~520 MB) | **~6.3% EN WER**; 25 European languages auto-detect | `sherpa-onnx` |
| **Russian (`ru`)** | `gigaam-v3-e2e-rnnt` | `Alexxerm/gigaam-v3-e2e-rnnt-sherpa-onnx` (fallback: `csukuangfj/...`) | ONNX `INT8` (~230 MB) | **Russian open-source SOTA**; native punctuation & casing. *(Set `feature_dim = 64` in `sherpa-onnx`.)* | `sherpa-onnx` |
| **Mixed / Code-Switching (`auto`)** | `whisper-large-v3-turbo` | `ggerganov/whisper.cpp` (MIT, HF) | GGML `Q5_0` (~550 MB) | Best zero-shot `LV+EN` / `RU+EN` mixed speech & technical jargon | `whisper.cpp` |

### Routing Rules (`ocap-ai::select_best_asr`)

1. If `code_switching == true` or `language == Auto` → `whisper-large-v3-turbo`
2. If `language == Lv` → `whisper-large-v3-lv-late-cv19`
3. If `language == En` → `parakeet-tdt-0.6b-v2`
4. If `language == Ru` → `gigaam-v3-e2e-rnnt`

---

## 2. On-Device Translation (`lv ↔ en ↔ ru`)

| Tier | Model ID | Direct Ungated Source | Size | Hardware Target | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Primary (Best Quality)** | `translategemma-4b-q4km` | `mradermacher/translategemma-4b-it-GGUF` *(fallback: `hlevring/translategemma-4b-it-GGUF`)* | ~2,450 MB (`Q4_K_M` GGUF) | Desktop & modern mobile (`>= 6 GB RAM`) | Official Google repo is gated; community GGUF mirrors download anonymously with no HF key. Display Gemma Terms attribution in-app. |
| **Low-RAM Fallback** | `nllb-200-distilled-600m-int8` | `Xenova/nllb-200-distilled-600M` (ONNX, HF) | ~420 MB (`INT8`) | Older phones / `< 6 GB RAM` | Direct 6-pair translation (`lv↔en`, `lv↔ru`, `en↔ru`). |

### Rate Limits & Resilience

- Hugging Face allows **3,000 anonymous `/resolve/` requests per 5-minute window per IP**. Single monolithic files (`.bin`, `.gguf`, `.tar.bz2`) use only 1–2 requests per download.
- The Milestone 2 Rust downloader must use:
  - HTTP `Range` (`206 Partial Content`) resumable downloads
  - `Retry-After` / exponential backoff on HTTP `429`
  - SHA-256 verification and `fallback_urls` failover

### Timing-Preserving Re-Alignment

1. Translate per sentence/utterance segment so grammar stays natural.
2. Re-project translated words proportionally across the original segment's `[start_ms, end_ms]` span (`ocap_ai::realign_translated_words`) weighted by character length so viral karaoke highlights stay locked to speaker cadence.

---

## 3. Complete "Captions Magic" Utilities Suite

| Utility | Engine / Model | Size | Behavior |
| :--- | :--- | :--- | :--- |
| **Silence / Dead-Air Trimmer** | `silero-vad-v6` (GitHub, MIT) | ~2 MB ONNX | Detects speech segments; removes pauses longer than `min_pause_ms` while keeping natural `padding_ms` breath margins |
| **Filler-Word Detection** | Built-in per-language dictionaries (`ocap-timeline`) | 0 MB (code) | Flags `LV` (*nu, ēē, mm, tā kā, nu jā*), `EN` (*um, uh, like, you know*), `RU` (*ээ, ну, типа, как бы, короче*) |
| **Voice Isolation & Loudness** | `deepfilternet-v3` (Rust-native!) + EBU R128 (`-14 LUFS`) | ~8 MB | Strips fan, wind, traffic, and room echo fully offline |
| **Auto-Zoom & Smart Framing** | `mediapipe-face-landmarker` (Google Storage) | ~4 MB | Tracks 468 3D facial landmarks; punches in/out smoothly on eye line |
| **Subject Cutout / Text-Behind-Subject** | Apple Vision (Apple OSes) + `modnet-cutout` ONNX (Android/Win/Linux) | 0 MB / ~25 MB | Foreground speaker matte for `z_layer: "behind_subject"` templates |
| **AI Eye Contact (2-Tier)** | **Tier 1 (All OSes, 60fps):** MediaPipe Iris/Eyelid landmarks + GPU fragment shader warp. **Tier 2 (Desktop opt-in):** Offline neural gaze-redirection ONNX | ~4 MB / optional pack | Battery-safe shader warp on phones; heavier neural model only on desktop GPUs |
| **Teleprompter** | Native camera overlay under front lens | 0 MB | Scroll speed, mirror mode, plus voice-paced auto-scroll driven by Silero VAD |

---

## 4. Font Requirements (Latvian + Cyrillic)

Every bundled/recommended viral template font **must** include full glyphs for:
- **Latvian diacritics:** `ā č ē ģ ī ķ ļ ņ š ū ž Ā Č Ē Ģ Ī Ķ Ļ Ņ Š Ū Ž`
- **Cyrillic:** `А–Я а–я Ё ё`
- **Latin:** `A–Z a–z 0–9`

Recommended SIL OFL fonts: **Montserrat**, **Inter**, **Rubik**, **Unbounded**, **Manrope**.

All canonical download URLs live in [`site/models.json`](../site/models.json) and `crates/ocap-ai/src/lib.rs`.
