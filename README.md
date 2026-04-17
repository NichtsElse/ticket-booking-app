# Aplikasi Pemesanan Tiket

Aplikasi mobile dan web cross-platform berbasis Flutter untuk mencari, memilih, dan memesan tiket berbagai jenis acara. Dibangun di atas Firebase sebagai backend dan Midtrans Sandbox sebagai payment gateway. Seluruh antarmuka dan pesan sistem menggunakan Bahasa Indonesia.

---

## Fitur Utama

### Autentikasi
- Registrasi dengan email, kata sandi, nama lengkap, dan nomor telepon
- Masuk menggunakan email/kata sandi atau Google Sign-In
- Reset kata sandi via email
- Rate limiting: akun dikunci 15 menit setelah 5 percobaan masuk gagal
- Auto-logout setelah 30 hari tidak aktif

### Pencarian dan Penemuan Acara
- Halaman beranda dengan acara unggulan dan acara akan datang
- Pencarian berdasarkan nama acara, penyelenggara, atau lokasi
- Filter kombinasi: kategori, rentang tanggal, rentang harga, dan kota
- Pagination dengan infinite scroll (20 item per halaman)
- Lazy loading dan caching gambar

### Detail Acara dan Pemilihan Tiket
- Informasi lengkap acara dengan format tanggal Indonesia (WIB)
- Ketersediaan tiket diperbarui secara real-time via Firestore listener
- Pemilihan jumlah tiket (maksimal 5 per pemesanan)
- Peta kursi interaktif untuk acara dengan denah tempat duduk
- Integrasi Google Maps untuk lokasi acara

### Keranjang dan Checkout
- Manajemen keranjang dengan update jumlah dan hapus item
- Form data pemesan dengan validasi sisi klien
- Rincian biaya: harga tiket, biaya layanan (2,5%), dan total
- Penguncian stok tiket sementara menggunakan Firestore Transaction
- Countdown timer 15 menit dengan auto-cancel saat kadaluarsa

### Pembayaran
- Integrasi Midtrans Sandbox via WebView (virtual account, GoPay, OVO, Dana, kartu kredit/debit)
- Mode demo untuk pengujian tanpa Midtrans
- Deteksi status pembayaran otomatis dari URL redirect
- Halaman konfirmasi dengan QR Code tiket setelah pembayaran berhasil

### Manajemen Tiket
- Halaman "Tiket Saya" dengan tab Menunggu, Selesai, dan Dibatalkan
- QR Code untuk setiap tiket yang dipesan
- Unduh tiket dalam format PDF
- Bagikan tiket melalui aplikasi lain
- Pembatalan pemesanan dengan peringatan kebijakan 24 jam
- Akses tiket offline menggunakan Hive (QR Code tetap tersedia tanpa internet)

### Notifikasi
- Push notification via Firebase Cloud Messaging (FCM)
- Notifikasi foreground menggunakan flutter_local_notifications
- Riwayat notifikasi real-time dari Firestore
- Deep link ke halaman relevan saat notifikasi diklik

### Panel Penyelenggara
- Dashboard statistik: total tiket terjual, total pendapatan, jumlah acara
- Formulir pembuatan acara dengan upload banner ke Firebase Storage
- Pengelolaan beberapa jenis tiket per acara (nama, harga, kuota)
- Pembatalan acara dengan notifikasi massal ke pemegang tiket
- Pemindai QR Code untuk verifikasi tiket di pintu masuk
- Pencatatan log verifikasi ke Firestore

### Performa dan Aksesibilitas
- Skeleton loading (shimmer) saat data dimuat
- Banner offline otomatis saat koneksi terputus
- Sinkronisasi data otomatis saat koneksi kembali
- Semantic labels pada semua elemen interaktif untuk screen reader
- Format tanggal `dd MMMM yyyy, HH:mm WIB` dan mata uang `Rp X.XXX.XXX`

---

## Prasyarat

- Flutter SDK >= 3.0.0
- Dart SDK >= 3.0.0
- Node.js >= 18 (untuk Firebase CLI dan Cloud Functions)
- Akun Firebase (free tier / Spark Plan mencukupi untuk development)
- Akun Midtrans Sandbox (opsional, mode demo tersedia untuk pengujian)

---

## Instalasi dan Menjalankan Proyek

### 1. Clone repositori

```bash
git clone <url-repositori>
cd ticket_booking_app
```

### 2. Install dependensi Flutter

```bash
flutter pub get
```

### 3. Konfigurasi Firebase

Buat proyek Firebase baru di [Firebase Console](https://console.firebase.google.com), lalu jalankan FlutterFire CLI:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Perintah ini akan menghasilkan `lib/firebase_options.dart` secara otomatis.

Letakkan file konfigurasi platform di lokasi yang sesuai:

| File | Lokasi |
|---|---|
| `google-services.json` | `android/app/` |
| `GoogleService-Info.plist` | `ios/Runner/` |

### 4. Generate kode Riverpod

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 5. Jalankan aplikasi

```bash
# Android atau iOS
flutter run

# Web (Chrome)
flutter run -d chrome

# Dengan Firebase Emulator (opsional)
flutter run --dart-define=USE_EMULATOR=true
```

### 6. Muat data demo (opsional)

Jalankan aplikasi dalam mode debug, masuk ke halaman **Pengaturan Developer** (tersedia di menu debug), lalu tekan tombol **Muat Data Demo**.

Akun demo yang tersedia setelah seed:

| Peran | Email | Kata Sandi |
|---|---|---|
| Pengguna | pengguna@demo.com | Demo1234 |
| Penyelenggara | penyelenggara@demo.com | Demo1234 |

### 7. Firebase Emulator (opsional)

```bash
firebase emulators:start
```

| Layanan | Port |
|---|---|
| Authentication | 9099 |
| Firestore | 8080 |
| Cloud Functions | 5001 |
| Storage | 9199 |

---

## Struktur Folder

```
ticket_booking_app/
├── lib/
│   ├── main.dart                        # Entry point, inisialisasi Firebase dan Hive
│   ├── firebase_options.dart            # Konfigurasi Firebase per platform
│   ├── core/
│   │   ├── exceptions/                  # Hierarki AppException (Auth, Booking, Payment, dll)
│   │   ├── router/                      # GoRouter config, AuthGuard, route definitions
│   │   ├── theme/                       # AppTheme (light/dark), warna, tipografi Poppins
│   │   └── utils/                       # Validators (statis), AppFormatters (Rupiah, tanggal)
│   ├── features/
│   │   ├── auth/
│   │   │   ├── data/                    # FirebaseAuthRepository
│   │   │   ├── domain/                  # AuthRepository interface, AuthNotifier, authStateProvider
│   │   │   └── presentation/            # LoginPage, RegisterPage, ForgotPasswordPage
│   │   ├── events/
│   │   │   ├── data/                    # FirestoreEventRepository
│   │   │   ├── domain/                  # EventRepository interface, EventFilter, providers
│   │   │   └── presentation/            # HomePage, SearchPage, EventDetailPage
│   │   ├── booking/
│   │   │   ├── data/                    # FirestoreBookingRepository
│   │   │   ├── domain/                  # BookingRepository, CartNotifier, CheckoutNotifier
│   │   │   └── presentation/            # CartPage, CheckoutPage, PaymentPage, PaymentSuccessPage
│   │   ├── tickets/
│   │   │   └── presentation/            # MyTicketsPage, TicketDetailPage
│   │   ├── organizer/
│   │   │   └── presentation/            # OrganizerDashboardPage, CreateEventPage, ManageEventPage, QRScannerPage
│   │   ├── notifications/
│   │   │   ├── domain/                  # notificationRepositoryProvider, userNotificationsProvider
│   │   │   └── presentation/            # NotificationsPage
│   │   ├── profile/
│   │   │   ├── data/                    # FirebaseUserRepository
│   │   │   ├── domain/                  # UserRepository interface, ProfileNotifier
│   │   │   └── presentation/            # ProfilePage
│   │   └── developer/
│   │       ├── data/                    # LocalSeedService
│   │       └── presentation/            # DeveloperSettingsPage (debug only)
│   └── shared/
│       ├── models/                      # BookingModel, EventModel, TicketModel, UserModel, dll
│       ├── providers/                   # connectivityProvider, seatMapProvider
│       ├── services/                    # FCMService, ConnectivityService, TicketCacheService, TicketPdfService, TicketVerificationService
│       └── widgets/                     # EventCard, OfflineBanner, SeatMapWidget
├── assets/
│   ├── fonts/                           # Poppins (Regular, Medium, SemiBold, Bold)
│   ├── icons/
│   └── images/
├── test/
│   ├── unit/                            # Unit test: validators, formatters, kalkulasi harga
│   ├── widget/                          # Widget test: halaman autentikasi, detail acara, keranjang
│   └── integration/                     # Integration test dengan Firebase Emulator Suite
├── firestore.rules                      # Security rules Firestore
├── firestore.indexes.json               # Indeks komposit Firestore
├── storage.rules                        # Security rules Firebase Storage
├── firebase.json                        # Konfigurasi Firebase Hosting dan Emulator
└── pubspec.yaml
```

---

## Teknologi yang Digunakan

### Framework dan Platform

| Teknologi | Versi | Keterangan |
|---|---|---|
| Flutter | >= 3.0.0 | Framework UI cross-platform (Android, iOS, Web) |
| Dart | >= 3.0.0 | Bahasa pemrograman |

### Backend (Firebase)

| Package | Versi | Keterangan |
|---|---|---|
| firebase_core | ^2.24 | Inisialisasi Firebase |
| firebase_auth | ^4.16 | Autentikasi pengguna |
| cloud_firestore | ^4.14 | Database NoSQL real-time |
| firebase_storage | ^11.6 | Penyimpanan file (foto profil, banner acara) |
| firebase_messaging | ^14.7 | Push notification (FCM) |
| cloud_functions | ^4.6 | Pemanggilan Cloud Functions (Midtrans) |
| google_sign_in | ^6.2 | Google Sign-In |

### State Management dan Navigasi

| Package | Versi | Keterangan |
|---|---|---|
| flutter_riverpod | ^2.4 | State management utama |
| riverpod_annotation | ^2.3 | Code generation untuk provider |
| go_router | ^13.2 | Navigasi deklaratif dengan AuthGuard |

### UI dan Utilitas

| Package | Keterangan |
|---|---|
| cached_network_image | Lazy loading dan caching gambar |
| shimmer | Skeleton loading animation |
| qr_flutter | Generate QR Code tiket |
| mobile_scanner | Pemindai QR Code (kamera) |
| webview_flutter | Midtrans Snap UI |
| image_picker | Pilih foto dari galeri atau kamera |
| pdf | Generate PDF tiket |
| share_plus | Berbagi file dan konten |
| url_launcher | Buka Google Maps dan URL eksternal |
| intl | Format tanggal dan mata uang Indonesia |
| flutter_local_notifications | Notifikasi lokal saat app di foreground |
| connectivity_plus | Deteksi status koneksi internet |
| hive + hive_flutter | Penyimpanan lokal tiket offline |
| uuid | Generate UUID v4 untuk kode tiket |

### Pembayaran

| Teknologi | Keterangan |
|---|---|
| Midtrans Sandbox | Payment gateway (virtual account, GoPay, OVO, Dana, kartu kredit/debit) |
| Cloud Function createMidtransTransaction | Membuat Snap token Midtrans |
| Cloud Function midtransWebhook | Menerima konfirmasi pembayaran dari Midtrans |

---

## Routing

| Path | Halaman | Autentikasi |
|---|---|---|
| `/masuk` | LoginPage | Tidak |
| `/daftar` | RegisterPage | Tidak |
| `/lupa-kata-sandi` | ForgotPasswordPage | Tidak |
| `/beranda` | HomePage | Ya |
| `/cari` | SearchPage | Ya |
| `/acara/:id` | EventDetailPage | Ya |
| `/keranjang` | CartPage | Ya |
| `/checkout/:bookingId` | CheckoutPage | Ya |
| `/pembayaran/:bookingId` | PaymentPage | Ya |
| `/pembayaran-berhasil/:bookingId` | PaymentSuccessPage | Ya |
| `/tiket-saya` | MyTicketsPage | Ya |
| `/tiket/:ticketId` | TicketDetailPage | Ya |
| `/profil` | ProfilePage | Ya |
| `/notifikasi` | NotificationsPage | Ya |
| `/penyelenggara` | OrganizerDashboardPage | Ya (penyelenggara) |
| `/penyelenggara/buat-acara` | CreateEventPage | Ya (penyelenggara) |
| `/penyelenggara/acara/:id` | ManageEventPage | Ya (penyelenggara) |
| `/pemindai-qr` | QRScannerPage | Ya (penyelenggara) |
| `/pengaturan-developer` | DeveloperSettingsPage | Ya (debug only) |

---

## Koleksi Firestore

| Koleksi | Deskripsi |
|---|---|
| `users/{userId}` | Profil pengguna, peran, FCM token, login attempt counter |
| `events/{eventId}` | Data acara, status, kategori, banner URL |
| `events/{eventId}/ticketTypes/{id}` | Jenis tiket: harga, kuota, sold, reserved |
| `bookings/{bookingId}` | Pemesanan: status, kode tiket, expiry 15 menit |
| `tickets/{ticketCode}` | Tiket individual dengan UUID v4 sebagai key |
| `payments/{paymentId}` | Riwayat transaksi Midtrans |
| `notifications/{notificationId}` | Notifikasi per pengguna |
| `verification_logs/{logId}` | Log pemindaian QR Code di pintu masuk |
| `seat_maps/{eventId}` | Konfigurasi denah kursi |

---

## Perintah Umum

```bash
# Install dependensi
flutter pub get

# Generate kode Riverpod dan Hive
dart run build_runner build --delete-conflicting-outputs

# Jalankan di emulator atau device
flutter run

# Build untuk web
flutter build web

# Deploy ke Firebase Hosting
firebase deploy --only hosting

# Jalankan semua test
flutter test

# Jalankan test dengan coverage
flutter test --coverage

# Jalankan Firebase Emulator
firebase emulators:start
```

---

## Catatan Deployment

- Firebase free tier (Spark Plan) mencukupi untuk development dan demo.
- Cloud Functions dengan outbound network calls (webhook Midtrans) memerlukan upgrade ke Blaze Plan.
- Untuk build produksi, ganti Midtrans Sandbox dengan kredensial production dan nonaktifkan mode demo.
- Pastikan `kDebugMode` tidak aktif pada build produksi agar halaman Developer Settings tidak dapat diakses.
