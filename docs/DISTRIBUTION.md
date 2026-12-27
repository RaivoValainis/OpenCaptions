# Distribution & Windows-Only CI/CD Guide

OpenCaptions is hosted and built entirely through **GitHub** (`RaivoValainis/OpenCaptions`), **GitHub Pages** (`https://raivovalainis.github.io/OpenCaptions/`), and direct ungated **Hugging Face / GitHub Releases** model downloads—with **zero Cloudflare R2 usage** and **no local Mac required**.

---

## 1. Platform Build Matrix (GitHub Actions)

Targets are strictly **native Mobile + Desktop** (Web runtime was evaluated and scratched).

| Target OS | Runner | Outputs | Signing / Distribution |
| :--- | :--- | :--- | :--- |
| **Windows** | `windows-latest` | `ocap-windows-x64.exe`, `ocap_ffi-windows-x64.dll` | GitHub Releases + GitHub Pages site |
| **Linux** | `ubuntu-latest` | `ocap-linux-x64`, `libocap_ffi-linux-x64.so` | GitHub Releases + GitHub Pages site |
| **Android** | `ubuntu-latest` | `libocap_ffi.so` (`arm64-v8a`, `armeabi-v7a`) + `.apk` | Direct APK + Obtainium + F-Droid/IzzyOnDroid |
| **macOS** | `macos-latest` | Universal `ocap`, `libocap_ffi.dylib` (`.app`/`.dmg`) | GitHub Releases (optional Apple notarization via secrets) |
| **iOS & iPadOS** | `macos-latest` | `libocap_ffi.a` (`aarch64-apple-ios`) + `.ipa` | Unsigned `.ipa` packaged for **SideStore / AltStore / Sideloadly / LiveContainer** |

---

## 2. Website Hosting — GitHub Pages (`site/`)

- **Live URL:** `https://raivovalainis.github.io/OpenCaptions/`
- **Workflow:** [`.github/workflows/pages.yml`](../.github/workflows/pages.yml) deploys `site/` automatically on pushes to `main` touching `site/**` (or via manual `workflow_dispatch`).
- **Served assets:**
  - `site/index.html` — Download portal styled per **Impeccable** & **Taste Skill** ([AGENTS.md](../AGENTS.md))
  - `site/altstore-source.json` — Official SideStore / AltStore JSON source
  - `site/models.json` — Canonical ungated Hugging Face / GitHub Releases model catalog

*(Why GitHub Pages over Cloudflare Workers for v1? Zero extra accounts, lives inside the same repo as source and Releases, and handles static downloads cleanly within 100 GB/mo while heavy AI model downloads come directly from Hugging Face.)*

---

## 3. Easy Installation for Non-Developers

### iOS & iPadOS (Global, \$0)
1. **SideStore (Recommended Free Path):** Add `https://raivovalainis.github.io/OpenCaptions/altstore-source.json` inside SideStore—installs and auto-refreshes over on-device Wi-Fi VPN with no computer needed after initial setup.
2. **LiveContainer:** Power users on a free Apple ID (3-app limit) can launch OpenCaptions inside LiveContainer without consuming one of their 3 app slots.
3. **Sideloadly (Windows/Mac):** Download `OpenCaptions-unsigned.ipa` from [GitHub Releases](https://github.com/RaivoValainis/OpenCaptions/releases) and drop it into Sideloadly.

### iOS & iPadOS (EU DMA Users — Best UX)
- **AltStore PAL** is free for EU users (subsidized by Epic MegaGrant) and gives 1-tap install + auto-updates with **no 7-day resigning**.
- Requires a **\$99/yr Apple Developer Program** membership solely for Apple's automated security **Notarization**.

### Android
- **Direct APK:** Download button on the GitHub Pages site / GitHub Releases.
- **Obtainium (Recommended for auto-updates):** Point Obtainium at `https://github.com/RaivoValainis/OpenCaptions`.
- **F-Droid / IzzyOnDroid:** Submit reproducible release build metadata once Flutter Android APKs are tagged.

### Desktop (Windows, macOS, Linux)
- Direct installers from [GitHub Releases](https://github.com/RaivoValainis/OpenCaptions/releases), including both the GUI editor and the `ocap` CLI/MCP server binary.

---

## 4. Testing iOS From Windows (No Mac Needed)

1. Download the `.ipa` artifact from GitHub Actions (`RaivoValainis/OpenCaptions`).
2. Sideload to your iPhone via **Sideloadly** or **SideStore**.
3. For USB device diagnostics and crash logs on Windows, use **`pymobiledevice3`**:
   ```powershell
   pip install pymobiledevice3
   pymobiledevice3 usbmux list
   pymobiledevice3 syslog live --process Runner
   ```

## 5. Local Developer Browser

Use **Brave** (`C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe`, configured via `CHROME_EXECUTABLE`).
