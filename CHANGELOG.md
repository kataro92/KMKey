# Changelog

## 1.0.1 — 2026-07-15

### Features
- **Settings** window (`⌘ ,`) with Start at login (`SMAppService`) and About
- Shift-aware Telex casing (all-caps vs title case)
- App icon and README screenshots

### Fixes
- More reliable composition with Shift held
- About credit: Developed by Phạm Huy Đức

## 1.0.0 — 2026-07-15

First public release.

### Features
- Vietnamese Telex via Accessibility CGEvent tap
- Control+Shift EN ↔ VI toggle
- Menu bar `EN`/`VI` with 🇻🇳 Vietnamese / 🇺🇸 English toggle
- Free tone marking (`vaxi` / `vaix`)
- Diphthong tone placement (`vaix` → vãi, `hoạt` vs `hòa`)
- Transform undo for English-in-VI (`ooo`, `nuww`, `loss`)
- Chrome omnibox-safe composition (always-inject + prefix replace)

### Packaging
- `scripts/install.sh` for local install
- `scripts/release.sh` for GitHub release ZIP
