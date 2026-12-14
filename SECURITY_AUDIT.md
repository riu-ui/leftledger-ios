# Sisaloka pre-public security audit

Date: 14 December 2026. Scope: static code audit of the iOS app in this repo. Not a substitute for physical-device testing or an external penetration test.

## Verdict

Fit to continue toward public release after physical iPhone testing and TestFlight. No central-server breach surface exists in this build.

## Checked and clean

- No network client code (no URLSession/sockets); only outbound links are Privacy Policy and Support pages.
- No hardcoded API keys, passwords, private keys, or user data in the repo.
- No bank login, PIN, OTP, full card number, CVV, scraping, SMS/inbox reading, analytics, ads, or external AI.
- Automation URL requires a per-install 32-byte random token stored in iOS Keychain; constant-ish comparison; rotate supported; token not persisted in the pending queue.
- Face ID/passcode lock, locks on resign-active, file protection complete entitlement.
- Privacy manifest: no tracking, no collected data types, UserDefaults reason CA92.1.
- Delete ALL data removes models, Keychain secrets, pending automation, and automation history.
- Demo data is generic; sample statement is synthetic.

## Fixed in this audit

- Copied automation URLs now expire from the clipboard after 60 seconds and stay local-only (previously the token-bearing URL stayed on the pasteboard indefinitely).
- Automation payments capped at 1 trillion, card label truncated to 120 chars, raw description to 200 chars.
- Statement import rejects files over 25 MB before reading them into memory.

## Remaining risks (accepted / to verify on device)

- A user who shares their automation URL shares the token; rotation is the remedy. Copy in-app warns about this.
- Device compromise or an unlocked lost phone exposes local records; Face ID + iPhone passcode are the boundary.
- Malicious statement files are parsed locally; size cap added, but parser fuzzing on device is still worthwhile.
- App-switcher snapshot may briefly show content before lock UI; verify on physical iPhone.
- Public repo exposes source code (no secrets in it). This is intentional transparency, not a data leak.

## Public gate

1. Physical iPhone install + first-run test.
2. TestFlight to a few testers.
3. App Store metadata, privacy labels (Data Not Collected while local-only), screenshots, review notes.
4. No enrolment/submission without owner approval.
