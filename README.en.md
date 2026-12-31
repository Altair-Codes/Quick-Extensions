# QuickExtensions (快捷扩展)

[中文](README.md) | English

**One click away, infinite possibilities.**

`QuickExtensions` (Chinese: **快捷扩展**, formerly `FrostClick`) is a free, MIT-licensed macOS Finder right-click & quick-action utility written in Rust and SwiftUI/AppKit. It runs completely offline with zero accounts, subscriptions, or telemetry, provides context-aware Finder menus (IDEs, Terminal, safe file templates, Favorites, Move/Copy, Folder Icons, Quick Info, Image Conversion, Cut & Paste, etc.), adopts native macOS frosted glass & Liquid Glass aesthetics, and ships with built-in GitHub Releases in-app updates.

- Repository: <https://github.com/Altair-Codes/Quick-Extensions>
- Latest Download (Universal Apple Silicon + Intel): <https://github.com/Altair-Codes/Quick-Extensions/releases/latest>
- Requirements: macOS 14.0+ (Liquid Glass conditionally enabled on macOS 26+)
- License: [MIT License](LICENSE)

---

## Highlights

- **Ultra-Lightweight Finder Sync Extension (`< 20 MB`)**: Host bakes `32×32` PNG menu icons in the background so the sandboxed `.appex` never touches `IconServices` caches in-process (`~7.1 MB` measured real-device footprint, `16 KB` `OS Alloc Once`).
- **Full-Scene Finder Menus (Blank Space / Single Folder / Single File / Multi-Select)**: Pin Terminal on top, group multiple IDEs cleanly, create Markdown/JSON/Word/Excel/PPT/Java/Vue/TS/custom templates safely via Rust `openat(..., O_CREAT | O_EXCL | O_NOFOLLOW)`, customize folder/file icons, view quick info + streaming MD5/SHA-256, convert images, cut/paste, dissolve folders, and more.
- **Native macOS Minimalist Console & NSServices**: Bento dashboard with live host & extension memory pills, drag-and-drop for `.app` bundles and folders, interactive menu preview, sanitized JSON import/export, bilingual (`zh-Hans` / `en`) app display names and menus, automatic one-time migration from legacy `Quick-Extensions` / `FrostClick`, and a dedicated Quick Actions window for `Services → Open with QuickExtensions…`.
- **In-App Self-Updater**: Checks GitHub Releases `update-manifest.json`, verifies SHA-256, Bundle ID, version, and code signature, then atomically replaces `/Applications/QuickExtensions.app` and relaunches.

---

## Build & Test from Source

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace --locked
xcodebuild -project mac/FrostClick.xcodeproj -scheme FrostClick -destination 'platform=macOS' test
```

Cloud builds via GitHub Actions automatically compile both `aarch64-apple-darwin` and `x86_64-apple-darwin` into a single Universal binary (`QuickExtensions-<version>-universal.dmg` & `.zip`) whenever a version tag `v*.*.*` is pushed.

---

## Documentation

- [Contributing Guide](CONTRIBUTING.md)
- [Privacy, Uninstall & Troubleshooting](docs/PRIVACY_AND_UNINSTALL.md)
- [Development Plan](PLAN.md)
- [Implementation & Verification Status](docs/STATUS.md)
