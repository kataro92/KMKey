# KMKey

Simple Vietnamese **Telex** keyboard for macOS. A lightweight alternative to KVKey / Unikey with instant **Control+Shift** EN ↔ VI switching.

Developed by **Phạm Huy Đức** ([@kataro92](https://github.com/kataro92)).

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![License: MIT](https://img.shields.io/badge/License-MIT-green)
![Version](https://img.shields.io/badge/version-1.0.1-informational)
![Telex](https://img.shields.io/badge/input-Telex-orange)

<p align="center">
  <img src="docs/screenshots/menu.png" alt="KMKey menu bar — Vietnamese, Settings, Quit" width="420" />
  &nbsp;
  <img src="docs/screenshots/settings.png" alt="KMKey Settings — Start at login and About" width="360" />
</p>

## Features

- **Telex only** — `as` → á, `dd` → đ, `tieengs` → tiếng, `coongj` → cộng
- **Control+Shift** toggles English ↔ Vietnamese (no slow input-source cycling)
- Menu bar indicator (`EN` / `VI`) with **🇻🇳 Vietnamese** / **🇺🇸 English** toggle
- **Settings** (`⌘ ,`) — start KMKey at login, About, and GitHub link
- Free marking, Unikey style — tones and marks can be typed anywhere in the word: `vaxi` / `vaix` → vãi, `vietej` → việt, `nguoiwf` → người, `tiesneg` → tiếng
- Single `w` types ư — `w` → ư, `tw` → tư, `nhwng` → nhưng
- Correct tone placement that follows the word as you type — `hoaf` → hòa, then `n` → hoàn; optional modern style (hoà, thuỷ)
- English fallback — words that cannot be Vietnamese stay as typed (`windows`, `class`, `text`, `use`, `pass`, `error`)
- Undo by repeating a key — `ooo` → oo, `ww` → w, `tesst` → test, `maxx` → max
- Backspace deletes the last visible letter and keeps the word editable (`việt` ⌫ → việ)
- Per-character casing — `Vieejt` → Việt, `VIEEJT` → VIỆT, `DDaf` → Đà
- Remote desktop / VM apps (Windows App, AnyDesk, TeamViewer, VNC, Parallels, …) get raw keys so the remote machine's Unikey works; any app can be turned off from the menu
- Works in Chrome omnibox, browsers, terminals, and most apps (Accessibility event tap)

## Requirements

- macOS 13 Ventura or later
- Accessibility permission (prompted on first launch)

## Install (release ZIP)

1. Download **KMKey-1.0.1-macos.zip** from [Releases](https://github.com/kataro92/KMKey/releases)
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
| `vietej` / `vieejt` | việt |
| `nguowif` / `nguoiwf` | người |
| `w` / `tw` / `nhwng` | ư / tư / nhưng |
| `dd` | đ |
| `ooo` | oo (undo ô) |
| `ww` | w (undo ư) |
| `tesst` | test (undo tone) |
| `loss` / `pass` / `windows` | kept as English |
| `asz` | a (z clears tone) |

Space, Return, Tab and punctuation commit the current word. If the word is not a valid
Vietnamese syllable (`use` → úe, `two` → tưo) the keys you typed are restored. A few
English words are also valid Vietnamese spellings (`test` → tét, `tree` → trê, `how` → hơ):
type the tone key twice (`tesst`) or switch to EN with Control+Shift.

Control+Shift toggles on release, and only when no other key was pressed with it, so
shortcuts such as Control+Shift+Tab keep working.

## Menu bar

- Title: `EN`, `VI`, or `VI⏸` when the frontmost app gets raw keys (remote desktop / VM / turned off)
- **Turn off in <app>** — per-app opt-out for the frontmost app
- Toggle: **🇻🇳 Vietnamese** / **🇺🇸 English**
- **Settings…** (`⌘ ,`) — launch at login + About
- **Quit** (`⌘ Q`)

## Build a release package

```bash
./scripts/release.sh          # → dist/KMKey-1.0.1-macos.zip
./scripts/release.sh 1.0.2    # custom version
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
├── docs/screenshots/   # README screenshots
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
