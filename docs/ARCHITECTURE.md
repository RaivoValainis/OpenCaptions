# Architecture Specification

OpenCaptions uses a **Decoupled Core Architecture**: a single shared Rust engine (`ocap-core` crates) powers all six native **Mobile + Desktop** targets (**iOS, iPadOS, macOS, Android, Windows, Linux**), while a single Flutter (`Impeller`) UI renders adaptive Phone, Tablet, and Desktop workspaces at 60/120fps.

> **Web Runtime Status — Scratched:** A browser/Web target (WASM + WebGPU + WebCodecs) was evaluated early and **explicitly scratched**. Mobile browsers enforce strict memory caps, introduce codec/audio-sync quirks, and suspend background tabs during long renders. Focusing purely on native Mobile + Desktop gives full access to `Metal`, `Vulkan`, `VideoToolbox`, `MediaCodec`, `whisper.cpp`, `sherpa-onnx`, and `llama.cpp` with zero server uploads.

## High-Level Diagram

```text
┌─────────────────────────────────────────────────────────────────────────┐
│  Flutter UI Layer (apps/opencaptions_app — Impeller 120fps)             │
│  [Transcript Editor] [Kinetic Preview] [Multi-Track Timeline]           │
│  [Viral Templates]   [Magic Utilities] [Teleprompter] [Model Manager]   │
└──────────────────────────────────┬──────────────────────────────────────┘
                                   │ FFI (flutter_rust_bridge v2)
┌──────────────────────────────────▼──────────────────────────────────────┐
│  ocap-ffi (Mobile + Desktop boundary — NO CLI/MCP dependencies)         │
└──────────────────────────────────┬──────────────────────────────────────┘
                                   │
┌──────────────────────────────────▼──────────────────────────────────────┐
│  Shared Rust Core (compiles to all 6 OSes)                              │
│  • ocap-schema   : Project EDL (.ocap.json) + Template DSL + SRT/ASS    │
│  • ocap-timeline : Unidirectional reducer, undo/redo, ripple cuts, VAD  │
│  • ocap-ai       : Ungated HF/GitHub model registry, routing, aligner   │
│  • ocap-render   : Caption frame evaluator, auto-zoom, FFmpeg builder   │
├─────────────────────────────────────────────────────────────────────────┤
│  Desktop-Only Developer & AI-Agent Layer (Win / macOS / Linux only)     │
│  • ocap-mcp      : Stdio JSON-RPC 2.0 MCP server for AI coding agents   │
│  • ocap-cli      : `ocap` headless CLI (models, templates, project, mcp)│
└─────────────────────────────────────────────────────────────────────────┘
```

## Crate Responsibilities & Dependency Graph

```text
ocap-schema  (leaf: serde, thiserror, uuid)
   ├── ocap-timeline  (depends on: ocap-schema)
   ├── ocap-ai        (depends on: ocap-schema, ocap-timeline)
   └── ocap-render    (depends on: ocap-schema, ocap-ai)
          ├── ocap-ffi  (mobile + desktop facade; MUST NEVER depend on cli/mcp)
          └── ocap-mcp  (desktop-only: cfg(not(any(ios, android))))
                 └── ocap-cli (desktop-only binary: `ocap`)
```

### Key Design Decisions

1. **Open, AI-Agent-Readable Project Format (`schemas/project.ocap.schema.json`)**
   Every project is a self-contained JSON Edit Decision List (`project.ocap.json`). A project edited by an AI agent via `ocap-mcp` on Windows opens identically on iPhone, iPad, Android, macOS, or Linux.

2. **Declarative Viral Subtitle Template DSL (`schemas/template.ocaptpl.schema.json`)**
   Inspired by **Tscaps** (MIT), templates define typography, Latvian/Cyrillic-safe fonts, color tokens, stroke/shadow, `z_layer` (`foreground` vs `behind_subject`), spring/easing animations, emoji triggers, and bilingual stacking as pure JSON—zero recompilation needed to create or share viral presets.

3. **Omniclip-Inspired Unidirectional Timeline Reducer (`ocap-timeline`)**
   All edits flow through `TimelineAction -> TimelineEngine::apply -> Project + UndoStack`. Transcript-first editing is a first-class action (`DeleteWords`, `RestoreWords`) that marks word tokens deleted and deterministically recomputes non-destructive cut ranges with configurable audio micro-crossfades (default `20ms`) to avoid clicks.

4. **Desktop-Only MCP & CLI**
   Mobile platforms (`ios`, `android`) exclude `ocap-mcp` and `ocap-cli` at the dependency-graph level (`ocap-ffi` never imports them) and via `#[cfg(not(any(target_os = "ios", target_os = "android")))]` guards inside `ocap-mcp`.

5. **Direct Ungated Model Distribution (No Cloudflare R2)**
   Models download directly from ungated Hugging Face `/resolve/main/` endpoints, GitHub Releases, and Google Storage—requiring **no HF API token** and **no per-model terms gate**. Every entry carries `fallback_urls` and is designed for HTTP `Range` resume + `Retry-After` backoff.

6. **Pure-Rust Milestone 1 Core, Feature-Gated Native Backends**
   Native C/C++ libraries (`whisper.cpp`, `sherpa-onnx`, `llama.cpp`, `DeepFilterNet`, `MediaPipe`) sit behind explicit Rust trait interfaces (`AsrEngine`, `TranslationEngine`, `VadEngine`, `AudioDenoiser`, `FaceTracker`, `SubjectSegmenter`, `GazeCorrector`) and Cargo feature flags (`native-whisper`, `native-onnx`, `native-llama`, `native-gpu`).

## Adaptive UI Strategy (Flutter + Impeller)

All UI work follows the **Impeccable** and **Taste Skill** design standards in [AGENTS.md](../AGENTS.md).

| Form Factor | Layout | Primary Ergonomics |
| :--- | :--- | :--- |
| **Phone (`iOS`, `Android`)** | Vertical preview + docked bottom sheet tabs (`Transcript`, `Timeline`, `Styles`, `Magic`, `Models`) | One-thumb word tapping, pinch-to-zoom timeline, floating camera teleprompter |
| **Tablet (`iPadOS`, Android tablets)** | 2-column split: preview left, transcript/styles right, full-width timeline bottom | Apple Pencil/stylus precision scrubbing, drag-and-drop B-roll |
| **Desktop (`macOS`, `Windows`, `Linux`)** | 3-pane NLE studio: Media/Templates/Magic left, preview center, transcript inspector right, multi-track timeline bottom | Keyboard shortcuts (`J/K/L`, `Space`, `Delete`), local MCP server toggle |

## Clean-Room & Licensing Policy

- Project license: **MIT**.
- Zero decompiled source, private API endpoints, extracted credentials, or DRM/paywall bypasses from closed-source apps (e.g., Captions, CapCut).
- UX workflows are independently specified by analyzing publicly observable interaction ergonomics.
- Third-party open-source inspirations are restricted to permissive licenses (`OpenCut`, `Tscaps`, `Omniclip` — all MIT). Copyleft (`AGPL-3.0`) projects such as `Concat` are not copied into this codebase.
