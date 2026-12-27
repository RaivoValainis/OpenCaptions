# OpenCaptions Flutter App (6 Platforms)

Adaptive **Impeller 120fps** UI targeting **iOS, iPadOS, macOS, Android, Windows, and Linux**, powered by the shared Rust core via `crates/ocap-ffi` (`flutter_rust_bridge` v2).

## One-Time Setup on Windows

```powershell
# 1. Install Flutter SDK (via winget or https://docs.flutter.dev/get-started/install/windows)
#    and verify:
flutter doctor

# 2. Generate platform runner folders (no local Mac needed; CI builds iOS/macOS)
cd c:\OpenCaptions\apps\opencaptions_app
flutter create --platforms=ios,macos,android,windows,linux --org org.opencaptions .

# 3. Install dependencies & run on Windows or connected Android
flutter pub get
flutter run -d windows
```

## Wiring `ocap-ffi` (`flutter_rust_bridge` v2)

```powershell
cargo install flutter_rust_bridge_codegen
# Point codegen at ../../crates/ocap-ffi/src/lib.rs -> lib/core/frb_generated.dart
```

Notice `ocap-ffi` never depends on `ocap-cli` or `ocap-mcp`, so mobile `.ipa`/`.apk` bundles exclude MCP/CLI cleanly.
