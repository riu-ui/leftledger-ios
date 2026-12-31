# Leftledger — App Store Submit Checklist

Status per 10 December 2026: **not submit-ready yet**. P0 code fixes and redesign are done locally. The remaining gates are build verification, physical-device testing, Apple Developer enrollment, App Store Connect record/metadata, and review preparation.

## Fixed values

- Public brand: **Leftledger**
- Suggested App Store name: **Leftledger: Budget & Cards** (26 characters)
- Suggested subtitle: **Left to spend, every day** (24 characters)
- Bundle ID: `id.riulexi.leftledger`
- Suggested SKU: `leftledger-ios-001`
- Version/build: `1.0` / `1`
- Platform: iPhone only, iOS 17+
- Category: Finance
- Price for v1: Free, no in-app purchases
- Privacy Policy: https://github.com/riu-ui/leftledger-ios/blob/main/docs/privacy.md
- Support: https://github.com/riu-ui/leftledger-ios/blob/main/docs/support.md
- Support email: riulexi@proton.me

## Gate 1 — Code safety before public build

- [x] Complete Info.plist bundle keys
- [x] App icon PNGs, including 1024×1024, no transparency
- [x] PrivacyInfo.xcprivacy with UserDefaults reason CA92.1
- [x] Remove bank connect from public target/UI
- [x] Remove External AI from public target/UI
- [x] Remove placeholder iCloud entitlement/toggle
- [x] Privacy and Support links inside Settings
- [x] Delete ALL data wipes local models, Keychain secrets, pending automation, and automation history
- [x] Name: Leftledger; bundle ID `id.riulexi.leftledger`; repo `riu-ui/leftledger-ios`
- [x] Add per-install secret token to Shortcuts automation URL; token is generated on-device, stored in Keychain, required for `leftledger://` and legacy `leftledger://` / `leftledger://`, rotatable in Automation settings, and never persisted in the pending queue
- [x] Replace demo bank/brand names with generic IDR demo data; demo transactions/accounts/budgets/subscriptions are marked and clear-demo removes all four types (device verification still pending)
- [x] Make IDR the default account/transaction/demo currency and remove the unused currency picker; explicit foreign-currency automation amounts remain supported
- [x] Add XCTest target; Indonesian CSV/semicolon/PDF fixtures and expected results are in `Tests/`, parser now handles Indonesian headers, day-first dates, Rp/IDR, dot-thousands/comma-decimal amounts, DB/DR/CR, and semicolon CSV. `LeftledgerTests` covers import fixtures, re-import duplicate detection, categorisation, recurring detection, report/budget math, and model encode/decode. Device import verification still pending
- [x] Replace SwiftData ModelContainer `fatalError` with non-destructive in-memory recovery mode and visible warning; saved store files are left untouched
- [ ] Test Face ID on physical iPhone; code default remains lock required, onboarding now waits until unlock, passcode fallback remains system-handled, and pending automation stores authorised payment fields without the secret
- [ ] Test empty state, demo state, import, budgets, subscriptions, analytics, reports, settings, and delete-all on a real iPhone

## Gate 2 — Build verification

- [ ] Push code and binary app icons to GitHub through a route that preserves PNG files
- [ ] Paste prepared workflows into GitHub; local `ios-build.yml` now runs `LeftledgerTests` on an iOS Simulator before the unsigned IPA build, and `testflight.yml` is ready. If a GitHub App cannot write `.github/workflows/*`, paste the files from this branch. See `WORKFLOW_SETUP.md`
- [ ] Run GitHub Actions/Xcode build and confirm the unit-test step passes
- [ ] Inspect built app Info.plist: bundle ID, executable, display name, version, build, launch screen, URL schemes
- [ ] Confirm app icon appears in the built bundle and on the Home Screen
- [ ] Install the new build on the user's iPhone and complete first-run testing
- [ ] Record build number, commit, artifact hash, device model, and iOS version tested

## Gate 3 — Apple Developer account

- [ ] Decide whether to enroll now; public App Store/TestFlight distribution requires Apple Developer Program membership
- [ ] Enroll as an individual unless a real legal entity will publish the app
- [ ] Confirm the seller name that will appear publicly; individual enrollment normally shows the person's legal name
- [ ] Complete agreements, tax, and banking sections if required by App Store Connect, even for a free app if prompted
- [ ] Create App Store Connect API key for CI upload; store key ID, issuer ID, and `.p8` only in GitHub secrets/secure storage, never in the repo or chat
- [ ] Add DEVELOPMENT_TEAM/signing configuration through the release workflow or Xcode project after enrollment

## Gate 4 — App Store Connect record

- [ ] Check name availability for **Leftledger: Budget & Cards** in App Store Connect
- [ ] Complete formal trademark clearance for Leftledger in relevant classes/jurisdictions before relying on the name commercially
- [ ] Create app record with bundle ID `id.riulexi.leftledger`; bundle ID cannot change after build upload
- [ ] Enter SKU `leftledger-ios-001`; SKU cannot change after app record creation
- [ ] Set primary language, category Finance, price Free, availability territories
- [ ] Answer age-rating questionnaire honestly; expected result is a low age rating, but do not pre-claim the result
- [ ] Answer export compliance; current Info.plist declares `ITSAppUsesNonExemptEncryption = false`, verify this remains true for the release build
- [ ] Add Privacy Policy URL and Support URL above
- [ ] Complete App Privacy answers: current intended answer is **Data Not Collected**, provided the release build still has no account, analytics, ads, external AI, bank connection, or server collection
- [ ] Confirm privacy answers match PrivacyInfo.xcprivacy and the live Privacy Policy

## Gate 5 — Product page metadata

### Draft copy

**Promotional text**
See what is left before you spend it. Leftledger keeps your cards, budgets, bills, and daily spending pace in one private place.

**Description**
Leftledger helps you see what is left before you spend it.

Import a bank or card statement you downloaded yourself, and Leftledger organises transactions, detects duplicates, finds recurring charges, and shows your budgets, cards, subscriptions, and spending pace in one calm black-and-orange dashboard.

What you can do:
- See left-to-spend and safe-to-spend per day
- Track cards and accounts without storing full card numbers
- Import CSV, XLSX, and PDF statements
- Correct a category once and teach Leftledger for next time
- Follow budgets, subscriptions, and upcoming bills
- View spending calendar, category breakdowns, forecasts, and reports
- Route Apple Pay payments through your own Shortcuts automation
- Lock the app with Face ID or device passcode

Private by design: Leftledger has no account, no ads, no tracking, and no bank login. Your financial records stay on your iPhone. Leftledger does not connect to banks, move money, or provide financial advice.

**Keywords draft**
budget,expense,tracker,money,cards,subscriptions,cashflow,statement,finance,spending

### Metadata tasks

- [ ] Finalise English description and promotional text
- [ ] Add Indonesian localization if the first release targets Indonesia
- [ ] Verify keyword field length and avoid competitor/trademark terms
- [ ] Capture at least one required iPhone Dynamic Island screenshot; prepare 5–6 portrait screenshots at an accepted size such as 1320×2868 or 1290×2796, no alpha channel
- [ ] Screenshot order: Left to spend hero; Cards; Spending calendar; Analytics; Budgets/subscriptions; Privacy/import
- [ ] Use generic demo data in screenshots, not real balances, real card numbers, or third-party bank branding presented as affiliation
- [ ] Optional: 15–30 second app preview after the app is stable on device

## Gate 6 — TestFlight before public release

- [x] Prepare release workflow locally: manual TestFlight archive/export/upload with cloud-managed signing/API key, secret cleanup, and failure logs; paste into GitHub and add secrets after enrollment
- [ ] Upload build 1.0 (1) or increment build number if that build string was already used
- [ ] Add TestFlight test information, feedback email, and what-to-test notes
- [ ] Internal test on the user's iPhone first
- [ ] Fix crashes, layout issues, import failures, Face ID lock problems, and automation problems found in TestFlight
- [ ] External TestFlight only after internal testing passes; first external build requires TestFlight review

## Gate 7 — App Review preparation

- [ ] State clearly in Review Notes: Leftledger is a local personal-finance tracker, not a bank, payment service, trading/investing service, lender, or financial adviser
- [ ] State no account or demo login is required
- [ ] Explain how reviewer can load demo data or import the bundled sample statement
- [ ] Explain Shortcuts automation: user creates it, Leftledger never reads other apps/SMS/notifications by itself, and it only receives payment details the user routes to it
- [ ] Explain Face ID is handled by iOS and no biometric data is collected
- [ ] Confirm every in-app link works, especially Privacy Policy and Support
- [ ] Confirm no placeholder screens, unfinished bank-connect UI, External AI claims, iCloud claims, or broken purchase flows remain
- [ ] Submit only after the exact release build has passed device testing

## Stop conditions

Do not submit if any of these remain true:

- Renamed build has not compiled successfully.
- App has not run on a physical iPhone.
- Name availability/trademark risk has not been checked.
- Automation token flow has not been verified on a physical iPhone with a real Shortcut.
- Privacy answers do not match the actual release build.
- Screenshots or description claim bank connection, live sync, AI advice, or other features not present in v1.

## Official references

- App information: https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/
- App privacy: https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy
- Screenshot specifications: https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/
- App Review: https://developer.apple.com/app-store/review/
- App Review Guidelines: https://developer.apple.com/app-store/review/guidelines
