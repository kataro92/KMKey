# Changelog

## Unreleased

### Typing engine (rewritten)
- Key-by-key Unikey-style Telex with a Vietnamese syllable parser (initial / nucleus / final)
- Single `w` → ư (`tw` → tư, `nhwng` → nhưng); `uow` → ươ, `thuowr` → thuở
- Marks and tones anywhere in the word (`vietej`, `nguoiwf`, `tiesneg`, `qusa`), tone re-placed as the word grows (`hoaf` → hòa → hoàn)
- English fallback: invalid words show and commit the raw keys (`windows`, `text`, `use`, `pass`, `error`)
- Backspace removes the last visible letter and keeps composing; a typo that broke the word is undone cleanly
- Per-character case (`Vieejt`, `VIEEJT`, `DDaf` → Đà); Return/Tab also commit
- Settings: modern tone placement, English restore, single-w toggle
- ~2,000 engine test cases (word corpus × tone positions × case × backspace)

### Fixes
- Remote desktop / VM apps no longer receive `aaaa`: KMKey passes raw keys to Windows App/Microsoft Remote Desktop, AnyDesk, TeamViewer, VNC, Screen Sharing, Parallels, VMware, UTM, … so the remote Unikey works; per-app "Turn off in <app>" menu item
- Synthesized text uses the base letter's key code instead of keycode 0 (`a`)
- A physical `a` key (keycode 0) or Backspace typed while injected events were in flight was passed through raw, breaking the word — removed that fallback; stale in-flight injects now time out
- Mouse clicks and app switches reset the composition (tone no longer lands in the previous word)
- Control+Shift toggles on release only, so Control+Shift+<key> shortcuts no longer flip the mode
- Forward Delete no longer acts as Backspace inside a word; a Return typed during injection is no longer lost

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
