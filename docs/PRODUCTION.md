# Production release checklist

Shipping KMKey beyond “works on my Mac” means **Developer ID signing + Apple notarization**. Without that, Gatekeeper blocks downloads for most users.

## Current state (v1.0.0)

| Item | Status |
|------|--------|
| App builds & runs | Yes |
| MIT license / README / GitHub Release ZIP | Yes |
| App icon | Yes |
| Apple Development signing (local install) | Yes (`./scripts/install.sh`) |
| **Developer ID Application** cert | Needed |
| **Notarization** | Needed |
| Stapled ticket in the ZIP | Needed |
| Mac App Store | Optional (different flow) |

## Path A — Direct download (recommended for open source)

Users get a ZIP/DMG from GitHub Releases. This is what most indie Mac tools do.

### 1. Apple Developer Program
- Enroll at [developer.apple.com](https://developer.apple.com) ($99/year)
- Account must be able to create **Developer ID** certificates

### 2. Certificates (Keychain / Xcode)
Create and install:
- **Developer ID Application** — signs `.app` for distribution outside the Mac App Store
- (Optional) **Developer ID Installer** — only if you ship a `.pkg`

In Xcode: Settings → Accounts → Manage Certificates → **+** → Developer ID Application

### 3. App-Specific password + notary credentials
```bash
# Once: store credentials for notarytool
xcrun notarytool store-credentials "KMKey-notary" \
  --apple-id "YOUR_APPLE_ID@email.com" \
  --team-id "YOUR_TEAM_ID" \
  --password "app-specific-password"
```
Create the app-specific password at [appleid.apple.com](https://appleid.apple.com) → Sign-In and Security → App-Specific Passwords.

### 4. Entitlements / hardened runtime
Release builds should use:
- Hardened Runtime (`--options runtime` — already used in `release.sh`)
- Only entitlements you need (KMKey mainly needs Accessibility at **runtime**, granted by the user in System Settings — not a special entitlement for the tap itself)

Avoid the App Sandbox for this app: CGEvent taps + Accessibility do not work well when sandboxed.

### 5. Build → sign → notarize → staple → zip
```bash
# Build ZIP (uses Developer ID if available)
./scripts/release.sh 1.0.1

# Notarize (after you have credentials)
./scripts/notarize.sh dist/KMKey-1.0.1-macos.zip
```

`notarize.sh` will:
1. Submit the ZIP (or a DMG) to Apple
2. Wait for approval
3. Staple the notarization ticket onto `KMKey.app`
4. Re-zip for GitHub Releases

### 6. Verify before publishing
```bash
spctl --assess --type execute -vv /path/to/KMKey.app
codesign --verify --deep --strict --verbose=2 /path/to/KMKey.app
xcrun stapler validate /path/to/KMKey.app
```
Expected: **accepted**, source = Notarized Developer ID.

### 7. GitHub Release
```bash
gh release create v1.0.1 \
  dist/KMKey-1.0.1-macos.zip \
  dist/KMKey-1.0.1-macos.zip.sha256 \
  --title "KMKey 1.0.1" \
  --notes-file CHANGELOG.md
```

### User-facing install (after notarization)
1. Download ZIP  
2. Move to `/Applications`  
3. Open normally — **no** right-click workaround  
4. Grant Accessibility once  

---

## Path B — Mac App Store

Heavier process; often a poor fit for Accessibility/CGEvent utilities.

| Extra requirement | Notes |
|-------------------|-------|
| Mac App Store certs | Different from Developer ID |
| Sandbox | Usually **required** — conflicts with event taps |
| App Review | Privacy strings, justification for Accessibility |
| Distribution | Via App Store only |

**Recommendation:** stay on Path A (Developer ID + notarization) unless you redesign around Input Method Kit only and can drop the CGEvent tap.

---

## Optional polish for “production”

- [ ] Bump version in `KMKey/Info.plist` + `project.yml` per release
- [ ] Sparkle or `gh` update checks for auto-update
- [ ] Privacy policy URL (if you ever collect crash data)
- [ ] `NSAppleEventsUsageDescription` / other usage strings if you add features that need them
- [ ] DMG with Applications symlink (nicer than ZIP)
- [ ] CI: build + notarize on tag with secrets in GitHub Actions
- [ ] Menu bar template icon (monochrome) in addition to the app icon

---

## Cost / time summary

| Item | Approx. |
|------|---------|
| Apple Developer Program | $99 / year |
| First-time cert + notary setup | 30–60 minutes |
| Each notarized release | a few minutes (`notarytool` wait) |

Until Developer ID + notarization are done, GitHub ZIPs remain “sideload with right-click Open” builds — fine for early testers, not ideal for production users.
