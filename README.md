# KMKey

Simple Vietnamese **Telex** keyboard for macOS. A lightweight alternative to KVKey / Unikey with instant **Control+Shift** EN ↔ VI switching.

Created by **Phạm Huy Đức** ([@kataro92](https://github.com/kataro92)).

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![License: MIT](https://img.shields.io/badge/License-MIT-green)
![Telex](https://img.shields.io/badge/input-Telex-orange)

## Features

- **Telex only** — `as` → á, `dd` → đ, `tieengs` → tiếng, `coongj` → cộng
- **Control+Shift** toggles English ↔ Vietnamese (no slow input-source cycling)
- Menu bar indicator (`EN` / `VI`) with **🇻🇳 Vietnamese** / **🇺🇸 English** toggle
- Free tone marking — `vaix` and `vaxi` both → vãi
- Correct diphthong tone placement — `vaix` → vãi (not vaĩ)
- Undo transforms for fast English in VI mode — `ooo` → oo, `nuww` → nuw, `loss` → los
- Works in Chrome omnibox, browsers, terminals, and most apps (Accessibility event tap)

## Requirements

- macOS 13 Ventura or later
- Accessibility permission (prompted on first launch)

## Install (release ZIP)

1. Download **KMKey-x.y.z-macos.zip** from [Releases](https://github.com/kataro92/KMKey/releases)
2. Unzip and move **KMKey.app** to `/Applications`
3. Open it (first time: right-click → **Open** if Gatekeeper warns)
4. Allow **Accessibility** when prompted  
   (System Settings → Privacy & Security → Accessibility → enable KMKey)
5. Press **Control+Shift** or use the menu bar item to switch to Vietnamese

## Install (from source)

```bash
git clone https://github.com/kataro92/KMKey.git
cd KMKey
./scripts/install.sh
```

Requires Xcode 16+ (or Command Line Tools with `xcodegen` and `xcodebuild`).

`install.sh` builds a Release app, codesigns it (Apple Development cert if available), installs to `/Applications/KMKey.app`, and launches it.

## Usage

| Input | Output |
|-------|--------|
| `tieengs` | tiếng |
| `coongj` | cộng |
| `hoaf` / `hofa` | hòa |
| `vaix` / `vaxi` | vãi |
| `dd` | đ |
| `ooo` | oo (undo ô) |
| `nuww` | nuw (undo ư) |
| `loss` | los (undo tone) |
| `asz` | a (z clears tone) |

Space and punctuation commit the current syllable.

## Menu bar

- Title: `EN` or `VI`
- Toggle: **🇻🇳 Vietnamese** / **🇺🇸 English**
- **Quit**

## Build a release package

```bash
./scripts/release.sh          # → dist/KMKey-1.0.0-macos.zip
./scripts/release.sh 1.0.1    # custom version
```

For a **Gatekeeper-friendly production build** (Developer ID + notarization), see [docs/PRODUCTION.md](docs/PRODUCTION.md).

## Development

```bash
# Engine + composition tests
./scripts/test_telex_scenarios.sh

# Regenerate Xcode project
xcodegen generate

# Debug build
xcodebuild -project KMKey.xcodeproj -scheme KMKey -configuration Debug build
```

## Project layout

```
KMKey/
├── KMKey/              # Menu bar app (CGEvent Telex + Control+Shift)
├── KMKeyInputMethod/   # Optional IMK bundle (embedded; not required for typing)
├── KMKeyEngine/        # Pure Swift Telex engine + tests
├── scripts/
│   ├── install.sh      # Build, sign, install locally
│   ├── release.sh      # Build distributable ZIP
│   └── test_telex_scenarios.sh
└── LICENSE
```

## How it works

KMKey runs as a menu bar app and uses an **Accessibility CGEvent tap** to compose Telex while Vietnamese mode is on. English mode passes keys through unchanged. Control+Shift flips the mode without touching macOS input sources.

## Troubleshooting

| Issue | Fix |
|-------|-----|
| Nothing happens when typing VI | Grant Accessibility to KMKey; remove stale KMKey entries and re-enable |
| Gatekeeper blocks the app | Right-click KMKey.app → Open |
| Accessibility breaks after rebuild | Prefer Apple Development signing via `./scripts/install.sh` (not ad-hoc) |
| Duplicate letters in Chrome URL bar | Update to latest release (fixed in 1.0.0) |

## License

[MIT](LICENSE) © 2026 Phạm Huy Đức
