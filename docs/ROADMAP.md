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

## Milestone 2 — Native On-Device Inference Backends
- [ ] Resumable model pack downloader in Rust (HTTP `Range`, `Retry-After` backoff on `429`, SHA-256 verification, `fallback_urls`) targeting ungated HF/GitHub URLs
- [ ] Feature-gated `whisper.cpp` integration (`whisper-large-v3-lv-late-cv19` + `whisper-large-v3-turbo`)
- [ ] Feature-gated `sherpa-onnx` integration (`parakeet-tdt-0.6b-v2`/`v3` + `gigaam-v3-e2e-rnnt` with `feature_dim = 64` + `silero-vad-v6`)
- [ ] `TranslateGemma 4B` (ungated GGUF via `llama.cpp` / LiteRT) + `NLLB-200 600M` (`onnxruntime`) backend integration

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
