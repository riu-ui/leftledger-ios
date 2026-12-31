# Leftledger workflow setup

Prepared 10 December 2026. These workflows are ready locally but are **not yet live in GitHub**. The Muse GitHub App cannot write `.github/workflows/*`, so the repository owner must paste/update them in the GitHub web editor. The Leftledger code and PNG icons must be pushed before either workflow can succeed.

Repository: https://github.com/riu-ui/leftledger-ios

## 1. Unsigned IPA workflow

File: `.github/workflows/ios-build.yml`

Purpose: run `LeftledgerTests` on an iOS Simulator, then compile Leftledger on `macos-15-intel`, inspect the built bundle, package `Leftledger.ipa` (internal product name retained), and upload artifact `leftledger-ios-unsigned-ipa` for Sideloadly/device testing.

It runs manually, on pull requests, or when `Leftledger/**`, `Leftledger.xcodeproj/**`, `LeftledgerTests/**`, or `Tests/**` changes on `main`.

Bundle checks included:

- `CFBundleIdentifier`
- `CFBundleDisplayName`
- `CFBundleShortVersionString`
- `CFBundleVersion`
- `PrivacyInfo.xcprivacy` present
- `sample-statement.csv` present
- App icon PNGs present in the built app

## 2. TestFlight workflow

File: `.github/workflows/testflight.yml`

Purpose: archive Release, export with App Store Connect destination `upload`, and send the build to TestFlight. Manual dispatch only; it does not run on push.

Prerequisites:

1. Apple Developer Program membership active.
2. App Store Connect app record exists for bundle ID `id.riulexi.leftledger`.
3. GitHub environment named `app-store` created if environment protection is desired.
4. GitHub Actions secrets configured:
   - `ASC_KEY_ID`
   - `ASC_ISSUER_ID`
   - `ASC_KEY_P8` — full contents of the `.p8` file
   - `APPLE_TEAM_ID`
5. API key role must be sufficient for cloud-managed signing/provisioning. If export fails with a cloud-signing permission error, verify the key role in App Store Connect before retrying.

The workflow writes the `.p8` only under `$RUNNER_TEMP`, chmods it `600`, generates ExportOptions.plist from the team secret, uses `-allowProvisioningUpdates` with App Store Connect API authentication for archive/export, uploads logs only on failure, and deletes the key in an `always()` cleanup step.

Build number: workflow input if supplied, otherwise GitHub run number. Marketing version remains `1.0` from the Xcode project.

## Paste order in GitHub web editor

1. Push/upload Leftledger code and PNG icons first.
2. Open https://github.com/riu-ui/leftledger-ios/tree/main/.github/workflows
3. Update `ios-build.yml` with the prepared unsigned workflow.
4. Create `testflight.yml` with the prepared TestFlight workflow.
5. Run **Build Leftledger iOS (unsigned IPA)** manually.
6. Download artifact, inspect/install on iPhone, and record result.
7. Only after Apple enrollment/app record/secrets exist, run **Upload Leftledger to TestFlight** manually.

## Stop conditions

- Do not run TestFlight workflow before the app record and secrets exist.
- Do not paste the `.p8` key into chat, issues, commits, or workflow YAML.
- Do not treat a green unsigned build as device-tested or App Store-ready.
- If the unsigned workflow fails, download `leftledger-build-log` and fix the first compiler error before changing runner/Xcode settings.
