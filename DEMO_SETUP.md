# Setup Demo Akun - Login Tanpa Verifikasi Email

## Panduan Cepat

### 1. Buat Akun Demo Manual (Cara Termudah)

1. Buka [Firebase Console](https://console.firebase.google.com/)
2. Pilih proyek Anda
3. Menuju ke **Authentication** → **Sign-in method**
4. Klik **Email/Password** → **Edit**
5. Matikan **"Email link (email verification)"**
6. Simpan perubahan

7. Kembali ke **Users** → **Add user**
8. Buat akun:
   - **Email**: `pengguna@demo.com`
   - **Password**: `Demo1234`
   - **Mark email as verified**: ✅ Centang
   - **Display name**: `Pengguna Demo`

9. Buat akun kedua:
   - **Email**: `penyelenggara@demo.com`
   - **Password**: `Demo1234`
   - **Mark email as verified**: ✅ Centang
   - **Display name**: `Penyelenggara Demo`

### 2. Menggunakan Cloud Function (Jika Sudah Setup)

Jika Anda sudah memiliki service account, Anda bisa menjalankan:

```bash
# Masuk ke direktori functions
cd functions

# Install dependencies
npm install

# Jalankan script
node enable-email-less-login.js
```

### 3. Login di Aplikasi

Sekarang Anda bisa login dengan:
- **User**: `pengguna@demo.com` / `Demo1234`
- **Organizer**: `penyelenggara@demo.com` / `Demo1234`

Tanpa harus menunggu verifikasi email!

---

## Troubleshooting

### Jika Login Gagal:

1. Periksa apakah email sudah diverifikasi di Firebase Console
2. Pastikan password sudah benar
3. Cek apakah ada batasan di Authentication settings
4. Hapus aplikasi dan install kembali

### Jika Error di Cloud Functions:

1. Pastikan service account sudah dikonfigurasi
2. Cek permission di Firebase Console
3. Jalankan di local emulator dulu:
   ```bash
   firebase emulators:start
   ```

---

## Penting!

Setelah setup, pastikan:
1. Email verification dimatikan di Firebase Console
2. Akun demo sudah dibuat dengan status "verified"
3. Password mudah diingat untuk testing