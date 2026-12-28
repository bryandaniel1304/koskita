# KosKita — Platform Pencarian & Rekomendasi Kos Adaptif

**Live web:** [koskita.kreasidigital-si.my.id](https://koskita.kreasidigital-si.my.id)

KosKita membantu pencari kos di sekitar **Karawaci, BSD, Serpong, dan Alam Sutera** menemukan kos yang paling cocok — bukan sekadar daftar, tetapi rekomendasi yang menyesuaikan diri dengan profil pengguna, termasuk untuk pengguna baru yang belum punya riwayat (*cold-start*).

Repo ini adalah rumah dari proyek tugas akhir **"Rancang Bangun Sistem Rekomendasi Kos Adaptif Menggunakan Hybrid Filtering dan User Profiling untuk Penanganan Cold-Start Pengguna Baru"** (Bryan Daniel Angelino, 2026): aplikasi Flutter, backend Laravel, dashboard penelitian, dokumen teknis, dan paket rilis Play Store.

## Fitur

- **Pencarian & rekomendasi:** daftar kos dengan filter, peta lokasi, perbandingan kos, favorit, serta rekomendasi adaptif berbasis *hybrid filtering* + *user profiling*.
- **Detail kos:** foto, fasilitas, aturan, tipe kamar, harga, serta ulasan & rating penyewa.
- **Booking & waitlist:** ajukan booking, pantau status, batalkan, dan lihat audit trail.
- **Komunikasi:** chat penyewa–pemilik, notifikasi, dan chatbot konsultasi kos.
- **Akun:** daftar/login email atau Google, verifikasi email, 2FA, profil & preferensi pencarian.
- **Portal pemilik:** kelola kos dan kamar, ketersediaan, serta statistik.
- **Admin & web publik:** panel admin, website publik dengan halaman per lokasi dan widget pencarian, kebijakan privasi & ketentuan, kuesioner SUS.
- **Rilis Play Store:** paket aplikasi Android + backend siap rilis di [`rilis-playstore/`](rilis-playstore/), lengkap dengan panduan build AAB dan deploy VPS.

## Arsitektur

| Bagian | Teknologi | Lokasi |
| --- | --- | --- |
| Aplikasi mobile | Flutter (Android), Provider, secure storage, shared preferences | `frontend/` |
| API & web publik | Laravel, Sanctum, Socialite (Google), Reverb, Sentry, PhpSpreadsheet | `backend/` |
| Dashboard penelitian | Laravel + Vite + Tailwind — evaluasi model, kuesioner SUS, responden | `research-dashboard/` |
| Rilis Play Store | Flutter app + backend + skrip build/deploy | `rilis-playstore/` |
| Dokumen & bukti | Diagram UML, bab 4, backtest simulasi, data penelitian | `docs/` |

Data penelitian (hasil scraping, responden anonim, skrip evaluasi) tersedia di repo terpisah **`koskita-data-penelitian`**.

## Menjalankan lokal

### Backend (API + web)

**Kebutuhan:** PHP 8.2+, Composer, MySQL, Node.js.

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
# buat database `koskita` di MySQL dan sesuaikan DB_* di .env
php artisan migrate --seed
npm install && npm run build
php artisan serve          # http://localhost:8000
```

Tes backend memakai database terpisah `koskita_test` — lihat petunjuk di [`backend/README.md`](backend/README.md).

### Aplikasi Flutter

```bash
cd frontend
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

Alamat API juga bisa diubah dari layar Login (tombol **Pengaturan Server**) atau lewat `API_BASE_URL`; konfigurasi ada di `frontend/lib/config/app_config.dart`.

### Dashboard penelitian

```bash
cd research-dashboard
composer install
npm install
cp .env.example .env
php artisan key:generate
php artisan serve          # terminal 1
npm run dev                # terminal 2 (Vite)
```

## Struktur repo

```
frontend/             aplikasi Flutter (skripsi)
backend/              API Laravel, web publik, panel admin (skripsi)
research-dashboard/   dashboard evaluasi rekomendasi, responden, SUS
rilis-playstore/      paket rilis Play Store (app + backend + deploy)
docs/                 diagram, dokumen bab 4, backtest simulasi
deploy/               catatan deploy cPanel
Buku_TA_*.pdf         naskah tugas akhir (Bab 1–3)
NEXT_STEPS_EXTERNAL_SERVICES.md   kredensial layanan eksternal (Sentry, FCM, Google, Midtrans, dll)
```

## Status & catatan

- Situs web berjalan di [koskita.kreasidigital-si.my.id](https://koskita.kreasidigital-si.my.id).
- Versi skripsi ada di `frontend/` + `backend/`; versi rilis mandiri ada di `rilis-playstore/` (dokumentasi di [`rilis-playstore/PANDUAN-PLAYSTORE.md`](rilis-playstore/PANDUAN-PLAYSTORE.md)). Branch `rilis-playstore` dipakai untuk deploy rilis.
- Evaluasi rekomendasi di `docs/backtest-simulasi/` memakai pengguna **sintetis** dan dilaporkan sebagai simulasi, bukan responden asli — lihat README-nya untuk metodologi.
- Layanan eksternal (Sentry, Firebase/FCM, Google Sign-In, payment gateway, email) membutuhkan kredensial milik sendiri; daftar langkahnya ada di [`NEXT_STEPS_EXTERNAL_SERVICES.md`](NEXT_STEPS_EXTERNAL_SERVICES.md).
- Kredensial (`.env`, service account, keystore rilis) tidak di-commit.

## Lisensi

Proyek penelitian & portofolio. Kode pihak ketiga mengikuti lisensi masing-masing (Laravel, Flutter, dan paket lain yang tercantum di `composer.json` / `pubspec.yaml`).
