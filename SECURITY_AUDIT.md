# Leftledger pre-public security audit

Date: 14 December 2026. Scope: static code audit of the iOS app in this repo. Not a substitute for physical-device testing or an external penetration test.

## Verdict

Fit to continue toward public release after physical iPhone testing and TestFlight. No central-server breach surface exists in this build.

## Checked and clean

- No network client code (no URLSession/sockets); only outbound links are Privacy Policy and Support pages.
- No hardcoded API keys, passwords, private keys, or user data in the repo.
- No bank login, PIN, OTP, full card number, CVV, scraping, SMS/inbox reading, analytics, ads, or external AI.
- Automation URL requires a per-install 32-byte random token stored in iOS Keychain; constant-ish comparison; rotate supported; token not persisted in the pending queue.
- File protection complete entitlement. (Face ID lock removed 17 Dec 2026, see note below.)
- Privacy manifest: no tracking, no collected data types, UserDefaults reason CA92.1.
- Delete ALL data removes models, Keychain secrets, pending automation, and automation history.
- Demo data is generic; sample statement is synthetic.

## Fixed in this audit

- Copied automation URLs now expire from the clipboard after 60 seconds and stay local-only (previously the token-bearing URL stayed on the pasteboard indefinitely).
- Automation payments capped at 1 trillion, card label truncated to 120 chars, raw description to 200 chars.
- Statement import rejects files over 25 MB before reading them into memory.

## Remaining risks (accepted / to verify on device)

- A user who shares their automation URL shares the token; rotation is the remedy. Copy in-app warns about this.
- Device compromise or an unlocked lost phone exposes local records; the iPhone lock is the boundary (no in-app Face ID lock since 17 Dec 2026).
- Malicious statement files are parsed locally; size cap added, but parser fuzzing on device is still worthwhile.
- App-switcher snapshot may briefly show content before lock UI; verify on physical iPhone.
- Public repo exposes source code (no secrets in it). This is intentional transparency, not a data leak.

## Public gate

1. Physical iPhone install + first-run test.
2. TestFlight to a few testers.
3. App Store metadata, privacy labels (Data Not Collected while local-only), screenshots, review notes.
4. No enrolment/submission without owner approval.

## Round 2 hardening (16 December 2026, owner order: fix everything until truly safe)

- Pending automation payment and last-received log moved from UserDefaults (plaintext plist) into Keychain (WhenUnlockedThisDeviceOnly); legacy defaults keys removed on write/clear.
- Automation notifications are now lock-screen safe: generic "Payment recorded" with no merchant, amount, account, or budget figures.
- Privacy overlay covers the UI whenever the scene is not active, so the app-switcher snapshot shows a lock screen instead of balances.
- Automation date clamped to the last 7 days / next hour; currency restricted to a whitelist (IDR/USD/SGD/EUR/GBP/JPY/MYR/AUD).
- Exported report files use unique names and complete file protection.
- XLSX inflate already capped at 4 MB per entry; statement file cap 25 MB from round 1 stands.

Still requires physical-device verification: splash animation, Shortcut token flow, import parsers, app-switcher snapshot, clipboard expiry. No static audit can prove those.


## Receipt scan (16 December 2026, owner-approved design applied)

- New `ReceiptScanService` / `ReceiptScanView`: VisionKit document camera or a user-picked photo, recognised with Apple's on-device Vision OCR (`VNRecognizeTextRequest`). No network code was added.
- The receipt photo is never uploaded and never written to disk by the app; only merchant/date/total/category/account fields the user reviews and confirms are stored, as a `Receipt Scan` transaction with the same fingerprint + fuzzy duplicate check as imports.
- Parsed total is capped at 1 trillion; raw recognised text stored truncated to 200 characters as the transaction description.
- `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` state the on-device, never-uploaded, never-saved behaviour; `docs/privacy.md` and `docs/support.md` updated to match.
- Still requires physical-device verification: camera scan, photo OCR accuracy on real Indonesian receipts, permission prompts.

## Update 17 Dec 2026 — Face ID lock removed (owner decision)

Owner: "jangan pakek faceid buat apa emg". The biometric gate, lock screen, Settings toggle, `NSFaceIDUsageDescription`, and `BiometricAuthService` were removed; the app opens via a ~1.1s splash straight to Home/onboarding. Kept: app-switcher privacy overlay, generic lock-screen notifications, Keychain automation token, file protection complete. Trade-off recorded honestly: anyone holding the unlocked iPhone can open Leftledger; protection is the device lock.
