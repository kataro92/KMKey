# KMKey

Simple Vietnamese **Telex** input method for macOS. A lightweight replacement for KVKey/Unikey with fast **Control+Shift** keyboard switching.

## Features

- Telex input only (`as` → `á`, `dd` → `đ`, `tieengs` → `tiếng`)
- Native macOS Input Method Kit integration
- **Control+Shift** toggles English ↔ Vietnamese instantly (no slow input-source cycling)
- Menu bar status indicator (`KMKey EN` / `KMKey VI`)

## Requirements

- macOS 13+
- Xcode 16+ (Swift 6)

## Build

```bash
git clone https://github.com/kataro92/KMKey.git
cd KMKey
swift test --package-path KMKeyEngine
xcodegen generate
xcodebuild -project KMKey.xcodeproj -scheme KMKey -configuration Release build
```

## Install

```bash
./scripts/install.sh
```

This copies:

- `KMKeyInputMethod.inputmethod` → `~/Library/Input Methods/`
- `KMKey.app` → `/Applications/`

## Enable

1. Open **System Settings → Keyboard → Input Sources**
2. Click **+** and add **KMKey**
3. Launch **KMKey** from Applications (menu bar icon appears)
4. Press **Control+Shift** to toggle between English and Vietnamese

## Usage

When KMKey Vietnamese mode is active, type Telex as usual:

| Input | Output |
|-------|--------|
| `xin chao` | xin chào (with tones) |
| `dd` | đ |
| `tieengs` | tiếng |
| `z` | removes tone from current syllable |

Word boundaries (space, punctuation) commit the composed syllable.

## Project layout

```
KMKey/
├── KMKey/                 # Menu bar app (hotkey + input source switcher)
├── KMKeyInputMethod/      # .inputmethod bundle (system IME)
├── KMKeyEngine/           # Pure Swift Telex engine + tests
└── scripts/install.sh
```

## Development

Run engine tests:

```bash
cd KMKeyEngine && swift test
```

Build debug:

```bash
xcodegen generate
xcodebuild -project KMKey.xcodeproj -scheme KMKey -configuration Debug build
```

## License

MIT
