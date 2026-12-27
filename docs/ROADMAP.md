# OpenCaptions Roadmap

**Target platforms:** Native **Mobile + Desktop** only (`iOS, iPadOS, macOS, Android, Windows, Linux`). Web runtime was evaluated and scratched.

## Milestone 1 — Foundation & Specs (Current)
- [x] MIT license, clean-room architecture, ungated HF/GitHub AI model matrix, and GitHub Pages distribution specs
- [x] `AGENTS.md` + vendored **Impeccable** and **Taste Skill** design skills
- [x] Formal JSON Schemas (`project.ocap.schema.json`, `template.ocaptpl.schema.json`)
- [x] 5 declarative viral subtitle templates (Latvian + Cyrillic safe)
- [x] Pure-Rust shared core (`ocap-schema`, `ocap-timeline`, `ocap-ai`, `ocap-render`, `ocap-ffi`)
- [x] Desktop-only `ocap-mcp` (stdio JSON-RPC 2.0) and `ocap-cli` (`ocap`)
- [x] Flutter 6-platform UI scaffold (Flutter 3.50+ / `material_ui`, adaptive Phone / Tablet / Desktop)
- [x] GitHub Pages site (`site/index.html`, `site/altstore-source.json`, `site/models.json`)
- [x] GitHub Actions CI, Pages deploy, and 6-platform release workflows

## Milestone 2 — On-Device Model Pipeline & Inference Adapters
- [x] Resumable model pack downloader in Rust (`ureq` + `rustls`, HTTP `Range`, `Retry-After` backoff on `429`/`503`, SHA-256 verification, `fallback_urls`, multi-file support) targeting ungated HF/GitHub URLs
- [x] Audio extraction (`ffmpeg` 16 kHz mono WAV), pure-Rust PCM16 WAV codec, and built-in offline `EnergyVad`
- [x] CLI/FFI/MCP wiring for model status/download/remove, WAV silence trimming, and translation timing re-alignment
- [x] `whisper.cpp`, `sherpa-onnx` (`--feat-dim=64` for GigaAM v3), and `TranslateGemma 4B` (`llama.cpp`) adapter structs + JSON word-timestamp parsers
- [ ] In-process C++/FFI `native-whisper`, `native-onnx` (`silero-vad-v6` + `sherpa-onnx`), and `native-llama` Cargo feature linkage

## Milestone 3 — Media Engine & Captions Magic
- [ ] `wgpu` GPU compositor + real-time kinetic subtitle renderer (exact parity with `.ocaptpl.json`)
- [ ] Hardware video decode/encode (`VideoToolbox`, `MediaCodec`, `NVENC`/`VAAPI`/`MediaFoundation`)
- [ ] `DeepFilterNet v3` Rust-native voice isolation + EBU R128 loudness normalization (`-14 LUFS`)
- [ ] `MediaPipe Face Landmarker` auto-zoom framing + 2-tier AI Eye Contact shader warp
- [ ] Apple Vision + `MODNet` ONNX speaker cutout for `behind_subject` viral templates

## Milestone 4 — Polished Flutter 6-Platform UX (Impeccable + Taste)
- [ ] `flutter_rust_bridge` v2 codegen wiring `ocap-ffi` to Flutter Riverpod controllers
- [ ] Full gesture-arena multi-track timeline (pinch-to-zoom, slip/trim, snap, keyframes, waveforms)
- [ ] Word-tap transcript-first editor with drag selection & live highlight scrubbing
- [ ] Built-in camera Teleprompter with voice-paced auto-scroll
- [ ] Template Editor & instant community `.ocaptpl.json` import/export

## Milestone 5 — Public Release & Ecosystem
- [ ] First release tag (`v0.1.0`) built via GitHub Actions across all 6 OSes
- [ ] Live GitHub Pages site (`https://raivovalainis.github.io/OpenCaptions/`) + verified SideStore/AltStore source
- [ ] Obtainium / IzzyOnDroid / F-Droid submission for Android
- [ ] Optional EU AltStore PAL notarization (requires Apple Developer membership)
- [ ] Community viral template gallery & AI-agent MCP cookbook
