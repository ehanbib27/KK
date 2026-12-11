# Tracker Tester — Kamus Bahasa Kutai (id.kdp.kamuskutai)
> Syarat produksi akun Personal baru: **minimal 20 tester opted-in selama minimal 14 hari berturut-turut** di closed testing. Selesai itu baru bisa apply ke production.
## Status hitungan
- Email unik terdaftar: **22**
- Orang unik (1 email utama/orang): **12 orang** ← ini angka amannya; 2 akun milik orang yang sama berisiko tidak dihitung Google sebagai 2 tester
- **Kurang: minimal 8 orang lagi** (targetkan 22–25 orang biar aman dari yang drop di tengah jalan)
## File CSV
| File | Isi | Untuk apa |
|---|---|---|
| `tester-play-upload.csv` | 22 email unik, 1/baris, tanpa header | Upload ke Play Console → Testers (semua email) |
| `tester-play-upload-12orang.csv` | 12 email utama (1/orang) | Alternatif aman — pakai ini kalau mau 1 akun/orang |
| `tester-arsip-22.csv` | nama,email,sumber (22 baris) | Arsip tracking saja — JANGAN di-upload (ada header+kolom nama) |
## Cara pakai
1. Play Console → aplikasi **Kamus Bahasa Kutai** → **Testing → Closed testing**.
2. Buat/edit rilis closed test → tab **Testers** → **Create email list** → beri nama (mis. `Tester Kamus Kutai`) → **Upload CSV file** → pilih `tester-play-upload.csv` (atau versi 12 orang).
3. **Save changes**.
4. Di daftar tester, centang checklist **"Testers need to opt in"** dll sesuai tampilan. Minta setiap tester membuka **link opt-in** yang muncul di rilis closed test (ada di halaman rilis: *"Share this link with testers"*) lalu klik **Begin testing / Join**.
5. **Penting soal login:** tester wajib login Play Store dengan Gmail yang terdaftar. Akun Gmail cadangan di file sumber seringnya **satu orang punya 2 akun** — kalau 1 orang login pakai 2 akun di HP yang sama, Google bisa menghitungnya 1 tester. Karena itu targetkan **20 orang berbeda**, bukan 20 email.
6. Setelah rilis disetujui & tester opt-in, **hitung 14 hari penuh**, jangan cabut tester di tengah jalan.
7. Setelah lolos, Play Console → **Production** → apply. (Kalau ditolak karena 'tester tidak aktif', buka lagi closed test-nya dan pastikan tester benar-benar membuka app dari link Play Store, bukan APK sideload.)
## Daftar akun (dari file sumber — password TIDAK dicantumkan di sini)
| # | Nama | Email | Catatan | Sudah opt-in? |
|---|---|---|---|---|
| 1 | Norma | waspadavirusroblox@gmail.com | email utama | ☐ |
| 2 | Norma | mbg35170@gmail.com | email cadangan | ☐ |
| 3 | Rosa | acacici65@gmail.com | email utama | ☐ |
| 4 | Rosa | ciciaca178@gmail.com | email cadangan | ☐ |
| 5 | Lala | zyalan64@gmail.com | email utama | ☐ |
| 6 | Lala | nssflaaz.1@gmail.com | email cadangan | ☐ |
| 7 | Mecca | searchcloverluck@gmail.com | 1 email (catatan 'Cuma 1 karena limit') | ☐ |
| 8 | Rayhan | perjiwaaa@gmail.com | email utama | ☐ |
| 9 | Rayhan | perjiwaa@gmail.com | email kedua | ☐ |
| 10 | Yolan | apaapakah@gmail.com | 1 email (catatan 'Cuma 1 karena limit') | ☐ |
| 11 | Ozi | ziroz487@gmail.com | email utama | ☐ |
| 12 | Ozi | zz5323393@gmail.com | email cadangan | ☐ |
| 13 | Fadil | padil1.1ajaajaaja@gmail.com | email utama | ☐ |
| 14 | Fadil | padiloke853@gmail.com | email cadangan | ☐ |
| 15 | Airlangga | erlanggakhp@gmail.com | email utama | ☐ |
| 16 | Airlangga | kungkangkang7667@gmail.com | email cadangan | ☐ |
| 17 | Muhammad Keffly | ujicoba3333330@gmail.com | email utama | ☐ |
| 18 | Muhammad Keffly | ujicoba555557@gmail.com | email cadangan | ☐ |
| 19 | Bunga Paulina Sahara | linasukuna1@gmail.com | email utama | ☐ |
| 20 | Bunga Paulina Sahara | haralina28@gmail.com | email cadangan | ☐ |
| 21 | Novi yanti putri | naokimasayuki241@gmail.com | email utama | ☐ |
| 22 | Novi yanti putri | bogdanovicilariy@gmail.com | email cadangan | ☐ |

## Yang dibuang saat ekstraksi
- 2 baris `Cuma 1 karena limit` (akun google.xlsx) — bukan email, catatan saja.
- Baris `Rizky` (akun google.xlsx) — nama tanpa email & tanpa password, tidak bisa didaftarkan.
- Karakter tak terlihat (LRM `\u200e`) di depan password Norma dibersihkan; `Searchcloverluck@` dinormalisasi jadi huruf kecil (gmail tidak case-sensitive).
- **Password dari kedua file sumber sengaja TIDAK ikut CSV/tracker ini.** Simpan file sumber asli di tempat aman terpisah; jangan commit ke git.

## GitHub Pages & CI

- Privacy Policy (Play Console URL): https://ehanbib27.github.io/KK/privacy/ — deployed by `.github/workflows/pages.yml` from `docs/` on push to `main`.
- CI: `.github/workflows/flutter.yml` runs `flutter analyze` + `flutter test` on every push/PR; on `main` it also builds the signed AAB (needs the `ANDROID_*` secrets below) and uploads it as a workflow artifact.
- Required repo secrets (Settings → Secrets and variables → Actions): `ANDROID_KEYSTORE_BASE64` (`base64 -w0 android/upload-keystore.jks`), `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS` (= `upload`).
