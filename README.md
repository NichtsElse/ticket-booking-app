# TiketKu — Aplikasi Pemesanan Tiket Acara (100% Gratis / Free Tier)

Aplikasi cross-platform (Web, Android, iOS, Desktop) berbasis **Flutter + Riverpod + GoRouter** untuk mencari, memilih kursi, memesan, dan memverifikasi e-tiket berbagai acara. Dirancang agar **100% gratis tanpa langganan berbayar atau kartu kredit**.

---

## Dua Mode Backend (Semuanya 100% Gratis)

1. **Mode Demo Lokal (Default — Langsung Jalan Tanpa Setup Cloud)**
   - Aktif otomatis saat kredensial Firebase belum diset.
   - Menggunakan `LocalDemoStore` + Hive lokal dengan data siap pakai:
     - **8 acara Indonesia** di 5 kategori (`musik`, `olahraga`, `teater`, `seminar`, `pameran`), termasuk peta kursi interaktif dan acara seminar gratis (`Rp 0`).
     - **Virtual Payment Gateway Gratis** (QRIS Instan, Virtual Account BCA/Mandiri/BNI/BRI, GoPay, OVO, DANA, ShopeePay).
     - **Akun Demo Siap Pakai** (tersedia tombol 1-klik di halaman Masuk):
       - **Pengguna**: `pengguna@demo.com` / `Demo1234`
       - **Penyelenggara**: `penyelenggara@demo.com` / `Demo1234`

2. **Mode Cloud Gratis (Firebase Spark Plan — Tanpa Blaze / Tanpa Kartu Kredit)**
   - Hanya memakai layanan gratis Firebase: **Firebase Authentication**, **Cloud Firestore**, dan **Firebase Hosting**.
   - Foto profil & banner acara disimpan lintas platform sebagai Data URI terkompresi atau URL HTTPS sehingga tidak membutuhkan Firebase Storage berbayar.
   - Transaksi stok tiket, peta kursi, dan penerbitan QR tiket berjalan atomik di Firestore tanpa membutuhkan Cloud Functions berbayar.

---

## Cara Menjalankan Proyek

### 1. Jalankan Langsung (Mode Demo Lokal)

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d chrome
```

### 2. Jalankan dengan Proyek Firebase Spark Anda (Opsional)

```bash
flutter run -d chrome \
  --dart-define=FIREBASE_API_KEY=your_api_key \
  --dart-define=FIREBASE_APP_ID=your_app_id \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=your_sender_id \
  --dart-define=FIREBASE_PROJECT_ID=your_project_id
```

Deploy rules, indeks, dan web hosting secara gratis:

```bash
flutter build web --release
firebase deploy --only firestore,hosting
```

---

## Fitur Utama

- **Autentikasi & Keamanan**: Masuk email/kata sandi, registrasi tervalidasi, reset kata sandi, Google Sign-In, serta rate-limiting login lokal.
- **Penemuan Acara Modern**: Hero pencarian, filter kategori, kota, rentang tanggal & harga, pagination infinite scroll, dan dukungan Light & Dark Mode penuh.
- **Detail Acara & Peta Kursi Interaktif**: `InteractiveViewer` (pinch-to-zoom & pan), pewarnaan per tier tiket, batas 5 tiket per pesanan, dan tombol bagikan acara.
- **Keranjang, Checkout & Pembayaran Gratis**: Dukungan multi-item keranjang, biaya layanan `Rp 0` untuk tiket gratis, countdown 15 menit, Virtual Payment Gateway, serta konfirmasi e-tiket QR.
- **E-Tiket Offline & PDF QR Code**: Carousel kartu tiket berlubang, cache offline Hive per pengguna, dan ekspor PDF lengkap dengan QR Code yang dapat dipindai.
- **Panel Penyelenggara & Pemindai QR**: KPI Bento Grid, pembuatan & pengelolaan acara, ekspor laporan penjualan CSV lintas platform, serta Pemindai QR (Kamera + Input Kode Manual).

---

## Menjalankan Pengujian

```bash
flutter analyze
flutter test
```
