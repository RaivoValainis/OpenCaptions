# OpenCaptions Roadmap

**Target platforms:** Native **Mobile + Desktop** only (`iOS, iPadOS, macOS, Android, Windows, Linux`). Web runtime was evaluated and scratched.

## Milestone 1 — Foundation & Specs (Complete)
- [x] MIT license, clean-room architecture, ungated HF/GitHub AI model matrix, and GitHub Pages distribution specs
- [x] `AGENTS.md` + vendored **Impeccable** and **Taste Skill** design skills
- [x] Formal JSON Schemas (`project.ocap.schema.json`, `template.ocaptpl.schema.json`)
- [x] 5 declarative viral subtitle templates (Latvian + Cyrillic safe)
- [x] Pure-Rust shared core (`ocap-schema`, `ocap-timeline`, `ocap-ai`, `ocap-render`, `ocap-ffi`)
- [x] Desktop-only `ocap-mcp` (stdio JSON-RPC 2.0, 9 tools) and `ocap-cli` (`ocap`)

## Milestone 2 — On-Device Model Pipeline & Inference Adapters (Complete)
- [x] Resumable model pack downloader in Rust (`ureq` + `rustls`, HTTP `Range`, `Retry-After` backoff on `429`/`503`, SHA-256 verification, `fallback_urls`, multi-file support) targeting ungated HF/GitHub URLs
- [x] Audio extraction (`ffmpeg` 16 kHz mono WAV), pure-Rust PCM16 WAV codec, and built-in offline `EnergyVad`
- [x] CLI/FFI/MCP wiring for model status/download/remove, WAV silence trimming, and translation timing re-alignment
- [x] `whisper.cpp`, `sherpa-onnx` (`--feat-dim=64` for GigaAM v3), and `TranslateGemma 4B` (`llama.cpp`) adapter structs + JSON word-timestamp parsers

## Milestone 3 — Media Engine & Captions Magic (Complete)
- [x] Pure-Rust audio DSP (`SoftGateDenoiser` + `-14.0 LUFS` RMS loudness normalizer & soft peak limiter)
- [x] Production WGSL GPU shaders (`BEHIND_SUBJECT_COMPOSITE_WGSL`, `EYE_CONTACT_IRIS_WARP_WGSL`)
- [x] Real multi-segment FFmpeg ripple-cut `filter_complex` builder (20 ms crossfades, `afftdn`, `ass` burn-in, `loudnorm`) + `ocap project export-video`
- [x] Real C-ABI (`extern "C"`) exports in `ocap-ffi` with uniform JSON envelope & safe `ocap_free_string`

## Milestone 4 — Flutter 6-Platform Studio UI (Complete)
- [x] Generated all 5 Flutter platform runners (`ios`, `macos`, `android`, `windows`, `linux`) + iOS Camera/Mic/Photos `Info.plist`
- [x] Real `dart:ffi` `NativeOcapBridge` wired to `ocap_ffi` + live Rust DLL integration test
- [x] Impeccable + Taste adaptive Studio UI (Phone / iPadOS / Desktop), transcript-first ripple editor with Undo/Redo, interactive multi-track timeline, 5 viral templates, Captions Magic switches, and front-lens Teleprompter overlay
- [x] Responsive widget tests across iPhone (`390×844`), iPadOS (`1024×1366`), and Desktop (`1440×900`)

## Milestone 5 — $0 Apple/6-Platform Distribution & Release Pipeline (Complete)
- [x] Live GitHub Pages site (`https://raivovalainis.github.io/OpenCaptions/`) with 1-tap `sidestore://` and `altstore://` install buttons & jargon-free non-dev guides
- [x] Full 6-platform GitHub Actions `release.yml` (Windows `.zip`, Linux `.tar.gz`, Android `.apk`, **$0 ad-hoc signed** macOS `.dmg`, **$0 unsigned** iOS `.ipa` + Simulator compile check)
- [x] `site/altstore-source.json` synced to `OpenCaptions-ios-unsigned.ipa`
- [x] Android SDK `cmdline-tools` + `platform-tools` + `platforms;android-35` + `emulator` installed locally on Windows

## Post-v0.1 Enhancements (Optional Future)
- [ ] In-process static C++/FFI linkage for `whisper.cpp`, `sherpa-onnx` (`silero-vad-v6`), and `llama.cpp` directly inside the mobile binary (removing external binary calls)
- [ ] Live hardware camera preview inside Teleprompter & native AVFoundation/Media3 scrubbing viewport
- [ ] Optional EU AltStore PAL Apple Notarization (requires paid \$99/yr Apple Developer Program)
