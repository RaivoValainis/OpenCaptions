# AGENTS.md — OpenCaptions

Instructions for AI coding agents working in `RaivoValainis/OpenCaptions`.

## 1. Mandatory Design Skills (Read First for All UI & Visual Work)

Before designing, modifying, or reviewing **any** UI component, Flutter screen, motion/easing curve, viral caption template aesthetic, or GitHub Pages (`site/`) page, **read and apply both vendored design skills**:

- **Impeccable:** [`.agents/skills/impeccable/SKILL.md`](.agents/skills/impeccable/SKILL.md)
- **Taste Skill:** [`.agents/skills/taste-skill/SKILL.md`](.agents/skills/taste-skill/SKILL.md)
- **Taste Copywriting (optional for marketing/UX copy):** [`.agents/skills/taste-copywriting/SKILL.md`](.agents/skills/taste-copywriting/SKILL.md)
- **Skill Discovery (`find-skills`):** [`.agents/skills/find-skills/SKILL.md`](.agents/skills/find-skills/SKILL.md) — use `npx skills find <query>` / `npx skills add <source>` to discover and install domain skills along development whenever a specialized workflow is needed.

Core expectations:
- **Zero generic AI slop** (no cookie-cutter dark-navy + neon-cyan/purple card grids, no bloated filler copy, no flat hierarchy).
- Intentional, tactile typography (full **Latvian diacritics** `ā č ē ģ ī ķ ļ ņ š ū ž` + **Cyrillic** `А–Я а–я Ё ё` coverage on every user-facing font).
- Strong hierarchy, deliberate spacing, disciplined contrast, and responsive layouts across Phone, Tablet, and Desktop.

## 2. Hard Architectural Scope

- **Platforms:** Native **Mobile + Desktop ONLY** — **iOS, iPadOS, macOS, Android, Windows, Linux**.
  - **Web runtime was evaluated and intentionally scratched.** Do NOT re-introduce WebAssembly/WebCodecs/browser editor targets.
- **On-Device AI Models:** Direct **ungated Hugging Face** and **GitHub Releases** downloads ONLY.
  - **Zero Cloudflare R2**, **zero HF API keys/tokens**, **zero per-model terms gating walls**.
  - Every model in `crates/ocap-ai` and `site/models.json` must have `ungated: true`, `primary_url: "https://..."`, optional `fallback_urls`, and support HTTP `Range` resume + `Retry-After` backoff on HTTP `429`.
- **Website Hosting:** **GitHub Pages** serving `site/` via `.github/workflows/pages.yml` (`https://raivovalainis.github.io/OpenCaptions/`). Do NOT re-add Cloudflare Workers (`wrangler.jsonc` / `web-portal/`).
- **Desktop vs. Mobile Boundary:**
  - `ocap-ffi` powers all 6 platforms and **MUST NEVER** depend on `ocap-cli` or `ocap-mcp`.
  - `ocap-mcp` (stdio JSON-RPC 2.0 MCP server) and `ocap-cli` (`ocap`) are **Desktop-only** (`Windows`, `macOS`, `Linux`).
- **Licensing & Clean-Room Rule:**
  - MIT License. No decompiled code, private API endpoints, extracted credentials, or DRM/paywall bypasses.
  - Permissive inspirations only (`OpenCut`, `Tscaps`, `Omniclip` — all MIT). Do not copy `AGPL-3.0` code (e.g., `Concat`).

## 3. Repository & Local Environment

- **GitHub Repository:** `https://github.com/RaivoValainis/OpenCaptions` (owner: `RaivoValainis`)
- **GitHub Pages URL:** `https://raivovalainis.github.io/OpenCaptions/`
- **AltStore / SideStore Source:** `https://raivovalainis.github.io/OpenCaptions/altstore-source.json`
- **Local Developer Browser:** **Brave** (`C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe`, set via `CHROME_EXECUTABLE`). Do not assume Chrome is installed.
- **Flutter SDK Note:** Flutter `3.50.x` deprecates `package:flutter/material.dart` in favor of `package:material_ui/material_ui.dart` (`material_ui: ^1.1.0`).

## 4. Verification Checklist

Run before finishing substantive edits:
```powershell
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
cargo run -p ocap-cli -- templates validate templates
cd apps/opencaptions_app; flutter analyze
```
