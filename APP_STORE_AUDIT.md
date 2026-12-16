# PAYFLOW App Store Blocker Audit

Tanggal audit: 10 Desember 2026
Scope: project lokal `~/workspace/payflow`, IPA hasil GitHub Actions run #9, dan aturan App Review yang relevan.
Metode: inspeksi statis kode/project + inspeksi isi IPA. App belum pernah terkonfirmasi berjalan di iPhone fisik.

## Verdict

**NOT READY untuk upload App Store / TestFlight.**

Compile sukses belum berarti bundle valid untuk distribusi. Ada blocker teknis di bundle, icon, privacy manifest, fitur belum selesai, dan risiko nama/trademark. Jalur paling aman adalah membuat versi “App Store-safe” sebagai personal finance tracker lokal, tanpa bank connect dan tanpa fitur setengah jadi, lalu uji lewat TestFlight.

## P0 — Blocker upload / review

### P0-1. Info.plist hasil build tidak lengkap

IPA run #9 tidak memiliki key penting berikut di `Payflow.app/Info.plist`:

- `CFBundleIdentifier`
- `CFBundleExecutable`
- `CFBundleName`
- `CFBundleShortVersionString`
- `CFBundleVersion`
- `CFBundlePackageType`
- `CFBundleIcons` / `CFBundleIconName`
- `UILaunchScreen` atau launch storyboard

Penyebabnya: `Payflow/Info.plist` hanya berisi Face ID, orientasi, display name, encryption flag, dan URL scheme. Project juga tidak mengaktifkan `GENERATE_INFOPLIST_FILE` atau `INFOPLIST_KEY_*` yang cukup.

Fix: lengkapi Info.plist dengan variabel build (`$(PRODUCT_BUNDLE_IDENTIFIER)`, `$(MARKETING_VERSION)`, `$(CURRENT_PROJECT_VERSION)`, dll.) atau aktifkan generated Info.plist secara benar, lalu verifikasi isi IPA/archive sebelum upload.

### P0-2. Tidak ada file gambar app icon

`AppIcon.appiconset/Contents.json` hanya berisi slot ukuran tanpa `filename`. Tidak ada file PNG/JPG icon di project. IPA juga tidak membawa `CFBundleIcons`.

Apple mewajibkan app icon imagery untuk distribusi App Store, dan iOS dapat mengenerate variasi dari satu gambar 1024×1024.

Fix: buat icon final 1024×1024, masukkan ke asset catalog, build ulang, verifikasi `Assets.car` dan Info.plist.

### P0-3. Nama PAYFLOW berisiko trademark dan konflik App Store

PAYFLOW adalah merek terdaftar PayPal untuk layanan keuangan/payment processing. Ada juga Payflow Digital dengan merek PAYFLOW untuk software/financial management dan app finance bernama Payflow.

Fix: ganti nama publik sebelum membuat App Store Connect record. Bundle ID juga jangan memakai domain yang tidak dimiliki, misalnya `com.payflow.app`; gunakan reverse-domain dari domain yang benar-benar dikuasai atau identifier netral yang unik.

Referensi:
- https://trademarks.justia.com/766/35/payflow-76635774.html
- https://www.trademarkelite.com/wipo/trademark/trademark-detail/1651540/PAYFLOW

### P0-4. Bank connect belum layak dibawa ke review

Integrations menampilkan 24 bank dan meminta user paste API key Brick/Brankas/direct. Masalahnya:

- Belum ada API key/partnership yang aktif.
- Endpoint Brick/Brankas di kode masih diberi komentar “VERIFY”.
- Direct URL dibuat dari pola tebakan `api.<shortname>.co.id/oauth`.
- Sync endpoint juga masih bentuk dugaan.
- Reviewer tidak bisa menyelesaikan flow.
- Apple dapat meminta dokumentasi partnership untuk financial apps.
- Disconnect hanya mengubah status lokal; token di Keychain tidak dihapus.

Fix v1: sembunyikan/hapus bank connect dari build publik. Posisikan app sebagai tracker lokal: import statement, manual correction, budget, subscription, automation Shortcuts. Bank connect hanya kembali setelah ada provider resmi, endpoint terverifikasi, dokumen partnership, privacy disclosure, dan legal entity bila diminta Apple.

### P0-5. Privacy Policy dan Support belum ada

Tidak ada link Privacy Policy, Terms, atau Support di dalam app. Apple mewajibkan link privacy policy di metadata App Store Connect dan di dalam app yang mudah diakses. Link support dengan kontak terbaru juga wajib dan semua link harus berfungsi.

Fix: buat halaman publik Privacy Policy + Support, tambahkan link di Settings/About, isi App Privacy labels secara akurat.

Referensi:
- https://developer.apple.com/app-store/review/guidelines
- https://developer.apple.com/app-store/review/

### P0-6. Privacy manifest belum ada

Project tidak memiliki `PrivacyInfo.xcprivacy`, tetapi memakai `UserDefaults` dan `@AppStorage` di banyak tempat. UserDefaults termasuk required-reason API.

Fix: tambah `PrivacyInfo.xcprivacy` dengan kategori `NSPrivacyAccessedAPICategoryUserDefaults` dan reason yang sesuai, misalnya `CA92.1` untuk data yang hanya diakses app sendiri. Pastikan file masuk Resources build phase.

### P0-7. iCloud entitlement placeholder dan toggle tidak bekerja

Entitlements meminta container `iCloud.com.payflow.app`, tetapi ModelContainer selalu memakai `cloudKitDatabase: .none`. Toggle iCloud di Settings hanya mengubah AppStorage dan secara eksplisit diabaikan saat launch (`_ = iCloudEnabled`). UI tetap mengklaim SwiftData akan sync lewat CloudKit.

Risiko: provisioning/signing gagal karena container belum tentu terdaftar di team, dan reviewer/user melihat fitur yang tidak bekerja.

Fix v1: hapus iCloud entitlement dan toggle, atau implementasikan CloudKit sungguhan dengan container milik team, migrasi, conflict handling, dan pengujian dua device.

### P0-8. Belum diuji di iPhone fisik

Bukti terakhir hanya compile sukses di GitHub Actions. Install Sideloadly belum terkonfirmasi selesai dan app belum terkonfirmasi dibuka di iPhone. Apple mewajibkan app diuji on-device untuk bug dan stabilitas sebelum submit.

Fix: setelah bundle diperbaiki, uji di iPhone fisik lewat TestFlight internal: first launch, Face ID/passcode, onboarding, import CSV/XLSX/PDF, automation URL, delete data, background lock, dan relaunch.

## P1 — Risiko reject / kualitas serius

### P1-1. External AI belum selesai

Settings punya toggle External AI dan consent alert. Assistant mengatakan user harus menambah API key di Settings, tetapi Settings tidak punya field API key dan tidak ada provider/network implementation. Ini fitur placeholder.

Fix: hapus/sembunyikan External AI di v1, atau implementasikan provider nyata dengan disclosure pihak ketiga, consent sebelum data dikirim, dan privacy label yang benar.

### P1-2. Face ID default dan onboarding belum teruji

`requireBiometrics` default true. ContentView menampilkan lock screen sambil mencoba menampilkan onboarding sheet. Flow ini belum pernah diuji di device dan bisa mengunci reviewer atau menampilkan urutan layar yang salah.

Fix: onboarding dulu, Face ID opt-in setelah user paham, sediakan review notes. Uji device tanpa Face ID dan device tanpa passcode.

### P1-3. Delete data tidak tuntas

- Delete ALL hanya menghapus transaksi.
- Delete demo hanya menghapus transaksi demo dan account demo; budget dan subscription demo tertinggal.
- Disconnect bank tidak menghapus token Keychain.
- UserDefaults automation log/pending URL tidak dibersihkan.

Fix: buat full wipe yang menghapus semua model, Keychain keys, automation log, pending URL, dan reset preference yang relevan. Demo clear harus menghapus semua entitas demo.

### P1-4. Automation URL tidak terautentikasi

Scheme `payflow://log-payment` generik dan tidak memakai secret. App/website lain dapat memanggil URL bila automation aktif, menyisipkan transaksi palsu, dan memicu notifikasi.

Fix: generate secret per instalasi, wajibkan parameter token, rotasi/reset dari Settings, dan pertimbangkan konfirmasi untuk sumber yang tidak dikenal.

### P1-5. Currency dan total multi-currency salah

Picker currency di Settings tidak dipakai untuk formatting. Hampir semua total diformat sebagai IDR. Transaksi/account dengan currency berbeda dijumlah mentah tanpa konversi. Budget form berlabel USD tetapi ditampilkan sebagai IDR. Demo amount bergaya USD tetapi currency default transaksi IDR.

Fix: tentukan base currency, simpan currency per transaksi/account/budget/subscription, jangan jumlahkan currency berbeda tanpa kurs, dan pakai Decimal/minor units untuk uang.

### P1-6. Parser statement belum siap untuk format Indonesia

`parseAmount` menghapus koma dan tidak menangani `Rp`, titik ribuan Indonesia, atau desimal koma dengan benar. Header CSV hanya mengenali nama Inggris tertentu. XLSX mengasumsikan `sharedStrings.xml` dan `sheet1.xml`. PDF regex cenderung format USD.

Fix: buat fixture statement Indonesia anonim untuk BCA/Mandiri/BRI/Jago dan bank lain, uji CSV/XLSX/PDF, tampilkan preview sebelum import, dan jangan import bila parsing ambigu.

### P1-7. Delapan tab terlalu banyak

Tab bar berisi Home, Transactions, Analytics, Budgets, Subscriptions, Assistant, Integrations, Settings. Di iPhone ini akan masuk pola More dan terasa seperti prototype.

Fix: maksimal lima tab utama, misalnya Home, Transactions, Analytics, Budgets, Settings. Subscriptions/Assistant/Automation masuk sebagai section dari Home/Settings.

### P1-8. Tidak ada automated tests

Tidak ada test target/file. Parser uang, dedup, automation, delete, dan currency adalah area yang wajib diuji.

Fix: tambah unit tests untuk ImportService, AutomationService, CategorizationEngine, RecurringDetector, ForecastEngine, dan data wipe.

## P2 — Perbaikan sebelum publik

- Settings menampilkan versi hardcoded `1.0.0`, sedangkan marketing version project `1.0`.
- AccentColor asset tidak mengikuti tema black-silver yang dikunci.
- Demo data memakai nama brand/bank nyata. Gunakan nama generik untuk screenshot publik.
- `fatalError` saat ModelContainer gagal dibuat dapat membuat app crash total setelah update/schema change. Tambahkan migration plan dan recovery path.
- Belum ada localization Indonesia padahal target bank Indonesia.
- Belum ada screenshot, deskripsi, keyword, age rating, support URL, privacy URL, dan review notes.
- Workflow GitHub saat ini hanya membuat unsigned IPA untuk Sideloadly. Untuk TestFlight/App Store perlu workflow archive/export/upload dengan App Store Connect API key dan signing team.
- Project belum memiliki `DEVELOPMENT_TEAM`; ini diisi setelah enroll Apple Developer Program.

## Yang sudah bagus

- Tidak ada third-party SDK.
- Tidak ditemukan secret/API key hardcoded.
- Tidak ada account creation, iklan, tracking, atau IAP yang belum selesai.
- Face ID usage description sudah ada.
- `ITSAppUsesNonExemptEncryption` sudah false.
- Data utama local-first dengan SwiftData.
- Automation tidak membaca SMS/notifikasi app lain secara diam-diam; user yang merutekan lewat Shortcuts.
- Demo data diberi label demo, walaupun penghapusannya belum tuntas.
- Semua file Swift utama sudah masuk Sources build phase dan asset catalog masuk Resources.

## Scope v1 yang disarankan

Nama baru, icon final, bundle ID baru, privacy/support pages, privacy manifest, Info.plist lengkap.

Fitur publik v1:
- Import CSV/XLSX/PDF dengan preview dan dedup.
- Transactions, kategori, koreksi merchant.
- Budgets dan subscriptions.
- Analytics/report lokal.
- Shortcuts automation dengan secret token.
- Face ID opt-in.
- Full data wipe.
- Demo data generik yang bisa dihapus tuntas.

Sembunyikan dari v1:
- Bank connect 24 bank.
- External AI.
- iCloud sync.
- Klaim koneksi bank atau cloud yang belum terbukti.

## Urutan perbaikan

1. Putuskan nama publik dan bundle ID.
2. Perbaiki Info.plist, icon, privacy manifest, entitlements.
3. Buat mode App Store-safe: hapus/sembunyikan bank connect, external AI, iCloud toggle.
4. Perbaiki delete/wipe, automation secret, currency, parser Indonesia.
5. Tambah tests dan fixture statement.
6. Enroll Apple Developer Program, buat app record, API key, workflow TestFlight.
7. Uji di iPhone fisik, buat privacy/support pages, screenshot, metadata, review notes.
8. Submit TestFlight external dulu sebelum App Store publik.


## Status perbaikan P0 — 10 Desember 2026

Sudah diperbaiki di project lokal:

- Info.plist bundle keys lengkap.
- App icon PNG semua ukuran termasuk 1024×1024.
- Bank connect dikeluarkan dari target dan UI.
- External AI dikeluarkan dari UI/logika.
- iCloud entitlement placeholder dan toggle dihapus.
- PrivacyInfo.xcprivacy ditambahkan dan masuk Resources.
- Privacy Policy dan Support dibuat di `docs/` dan ditautkan dari Settings.
- Delete ALL data sekarang menghapus semua model lokal, Keychain app secrets, pending automation, dan automation log.

Masih belum selesai:

- Nama publik PAYFLOW dan bundle ID `com.payflow.app` belum diganti karena nama pengganti belum dipilih.
- Privacy/Support URL GitHub sudah aktif: https://github.com/riu-ui/leftledger-ios/blob/main/docs/privacy.md dan https://github.com/riu-ui/leftledger-ios/blob/main/docs/support.md
- Build baru belum diverifikasi di GitHub Actions/Xcode.
- App belum diuji di iPhone fisik/TestFlight.
- Apple Developer Program, app record, signing, metadata, screenshot, dan review notes belum dibuat.


## Rename applied 10 December 2026

User selected **Leftledger**. Local project now uses display name/target/product Leftledger, bundle ID `id.riulexi.leftledger`, primary automation scheme `leftledger://`, and legacy `payflow://` acceptance. Privacy/support docs were renamed locally; live GitHub copies must be updated before submission. Final App Store Connect name availability and trademark clearance remain unverified.
