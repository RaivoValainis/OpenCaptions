# OpenCaptions

Free, open-source (**MIT**), **100% on-device** AI video editor built around the transcript-first viral-captions workflow—exclusively targeting native **Mobile + Desktop**: **iOS, iPadOS, macOS, Android, Windows, and Linux**.

*(A browser/Web runtime was evaluated early and scratched due to mobile WebAssembly/WebGPU RAM limits, codec quirks, and background tab suspension.)*

No subscriptions. No watermarks. No Hugging Face API keys. No cloud uploads.

## v1 Focus Languages

Every language uses its best ungated specialist on-device ASR model—downloaded directly from **Hugging Face** or **GitHub Releases** (zero Cloudflare R2, zero API key, zero terms gate):

- **Latvian (`lv`)** — `AiLab-IMCS-UL/whisper-large-v3-lv-late-cv19` (Apache-2.0, ungated GGML Q4_K / Q5_0, ~3.2–4.8% clean WER vs ~19–29% on stock Whisper)
- **English (`en`)** — `NVIDIA Parakeet TDT 0.6B v2` (or `v3` for EU auto-detect, `sherpa-onnx` INT8, ~5.6–6.0% WER with native token durations)
- **Russian (`ru`)** — `SberDevices GigaAM v3 E2E RNN-T` (`sherpa-onnx` INT8, ~230 MB, native punctuation & casing)
- **Code-switching (`auto`)** — `Whisper Large v3 Turbo` (`ggerganov/whisper.cpp` GGML Q5_0)
- **Translation (`lv ↔ en ↔ ru`)** — `TranslateGemma 4B` (ungated community GGUF mirrors via `llama.cpp` / LiteRT) + low-RAM `Distilled NLLB-200 600M` (INT8 ONNX)

See [docs/AI_MODELS.md](docs/AI_MODELS.md) for direct URLs and the full Captions Magic suite (**Silero VAD v6**, **DeepFilterNet v3**, **MediaPipe Face Landmarker**, **MODNet / Apple Vision**, **2-tier AI Eye Contact**, and voice-paced **Teleprompter**).

## Architecture

- **Shared Rust Core (`crates/`)** — compiles to all 6 platforms with zero Python/cloud runtime:
  - `ocap-schema` — strongly typed `.ocap.json` project EDL, `.ocaptpl.json` viral caption template DSL, SRT/ASS exporters (full Latvian diacritics & Cyrillic UTF-8)
  - `ocap-timeline` — Omniclip-inspired unidirectional command/state reducer, undo/redo, transcript-first ripple delete, silence trimming, LV/EN/RU filler-word detection
  - `ocap-ai` — ungated Hugging Face / GitHub Releases model registry, smart language/RAM routing, timing-preserving translation re-aligner, and native backend trait contracts
  - `ocap-render` — declarative caption frame evaluator (easing curves, `behind_subject` z-layer), auto-zoom keyframe generator, FFmpeg HW encoder argument builder
  - `ocap-ffi` — mobile + desktop FFI facade (ready for `flutter_rust_bridge` v2; deliberately excludes CLI/MCP)
- **Desktop-Only Developer & AI-Agent Tooling** (`Windows`, `macOS`, `Linux` only):
  - `ocap-mcp` — stdio JSON-RPC 2.0 **Model Context Protocol** server for AI coding agents
  - `ocap-cli` — headless `ocap` CLI (`models`, `templates`, `project`, `mcp`)
- **Flutter UI (`apps/opencaptions_app/`)** — 120fps Impeller rendering with adaptive layouts across Phone, iPadOS Tablet, and Desktop (Flutter 3.50+ / `material_ui`).
- **GitHub Pages Site (`site/`)** — download portal, `altstore-source.json`, and `models.json` hosted at **https://raivovalainis.github.io/OpenCaptions/**.
- **6-Platform CI/CD (`.github/workflows/`)** — builds Windows, Linux, Android NDK, macOS universal, and iOS ARM64 via GitHub Actions (no local Mac required).

## Design Standards & Agent Guidance

All UI, Flutter, and site work follows the vendored **Impeccable** and **Taste Skill** design standards documented in [AGENTS.md](AGENTS.md).

## Clean-Room MIT Acknowledgements

OpenCaptions is strictly clean-room—no decompiled code, no private APIs, no DRM/paywall bypass. Architectural patterns are inspired by MIT-licensed open-source projects:

- **OpenCut** (`OpenCut-app/OpenCut`, MIT) — Rust GPU compositor core, Editor API, and Desktop MCP workflow
- **Tscaps** (`francozanardi/tscaps`, MIT) — agent-friendly declarative caption document & template model
- **Omniclip** (`omni-media/omniclip`, MIT) — unidirectional `Actions -> State -> Controllers -> Views` timeline state pattern

## Quickstart (Rust Core, CLI & MCP)

```bash
# Run all unit tests across all 7 crates (pure-Rust Milestone 1 core)
cargo test --workspace

# Inspect the ungated LV/EN/RU model catalog
cargo run -p ocap-cli -- models list

# Validate viral subtitle templates
cargo run -p ocap-cli -- templates validate templates

# Create a Latvian project and export SRT
cargo run -p ocap-cli -- project new demo-lv --lang lv --out demo.ocap.json
cargo run -p ocap-cli -- project export-srt demo.ocap.json --out demo.srt

# Launch the Desktop MCP server on stdio
cargo run -p ocap-cli -- mcp
```

## Non-Developer Installs

- **iOS / iPadOS (Global, \$0):** Add [`https://raivovalainis.github.io/OpenCaptions/altstore-source.json`](https://raivovalainis.github.io/OpenCaptions/altstore-source.json) in **SideStore** (or sideload the GitHub Actions `.ipa` via **Sideloadly** / **LiveContainer**).
- **iOS / iPadOS (EU DMA):** Eligible via **AltStore PAL** once notarized.
- **Android:** Direct `.apk` download from [GitHub Releases](https://github.com/RaivoValainis/OpenCaptions/releases), or **Obtainium** for auto-updates.
- **Windows / macOS / Linux:** Direct installers on [GitHub Releases](https://github.com/RaivoValainis/OpenCaptions/releases).

## Documentation

- [AGENTS.md](AGENTS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [On-Device AI Models & Magic Utilities](docs/AI_MODELS.md)
- [Distribution & Windows-Only CI/CD](docs/DISTRIBUTION.md)
- [Roadmap](docs/ROADMAP.md)
- [Flutter App Setup](apps/opencaptions_app/README.md)

## License

[MIT](LICENSE)
