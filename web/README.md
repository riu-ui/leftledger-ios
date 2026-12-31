# Leftledger Web (PWA)

Installable web version of Leftledger for testing on iPhone Safari before a native App Store build. Records stay in IndexedDB on the device. There is no backend, no account, and no analytics.

## Run locally

```bash
cd web
npm run build
python3 -m http.server 4173 --bind 127.0.0.1
```

Open `http://127.0.0.1:4173`. Parser checks: `npm test`.

## Install on iPhone

1. Open the site in **Safari** (Add to Home Screen is a Safari feature).
2. Tap **Share**.
3. Tap **Add to Home Screen**.
4. Open Leftledger from the Home Screen for standalone display, safe-area layout, and offline cache.

## Ported

Home (left-to-spend, forecast, 6-month chart, calendar, cards, recent), transactions (search, filters, detail, category learning), CSV import including Indonesian formats, optional XLSX, pasted PDF-style lines, analytics, budgets, subscription detection, local insights, settings (demo data, export, delete all), English + Indonesian.

## Unavailable on web

Face ID / app lock, Shortcuts / Apple Pay automation, receipt camera OCR, local payment notifications. Use CSV import instead.

The native Swift app is unchanged.
