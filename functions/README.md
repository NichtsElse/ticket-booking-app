# Cloud Functions — Aplikasi Pemesanan Tiket

## Fungsi yang Tersedia

### `createMidtransTransaction` (HTTPS Callable)

Membuat transaksi Midtrans Snap dan mengembalikan `snap_token` serta `redirect_url`.

**Parameter:**
| Field | Tipe | Keterangan |
|---|---|---|
| `bookingId` | string | ID dokumen booking di Firestore |
| `amount` | number | Total pembayaran dalam Rupiah |
| `customerName` | string | Nama lengkap pemesan |
| `customerEmail` | string | Email pemesan |
| `customerPhone` | string | Nomor telepon pemesan |

**Response:**
```json
{
  "snap_token": "...",
  "redirect_url": "https://app.sandbox.midtrans.com/snap/v2/vtweb/..."
}
```

---

## Konfigurasi Midtrans Server Key

Fungsi ini memerlukan Midtrans Server Key untuk memanggil Snap API.
**Jangan pernah hardcode server key di kode sumber.**

### Cara mengatur server key (Firebase Functions Config):

```bash
firebase functions:config:set midtrans.server_key="SB-Mid-server-XXXXXXXXXXXXXXXXXXXXXXXX"
```

Untuk melihat konfigurasi yang sudah diset:

```bash
firebase functions:config:get
```

### Alternatif: Environment Variable

Jika menggunakan Firebase Functions Gen 2 atau emulator lokal, set environment variable:

```bash
export MIDTRANS_SERVER_KEY="SB-Mid-server-XXXXXXXXXXXXXXXXXXXXXXXX"
```

Atau buat file `.env` di folder `functions/` (jangan di-commit ke git):

```
MIDTRANS_SERVER_KEY=SB-Mid-server-XXXXXXXXXXXXXXXXXXXXXXXX
```

### Mendapatkan Server Key Midtrans Sandbox

1. Login ke [Midtrans Dashboard Sandbox](https://dashboard.sandbox.midtrans.com)
2. Buka **Settings → Access Keys**
3. Salin **Server Key** (diawali dengan `SB-Mid-server-`)

---

## Deploy

```bash
# Deploy semua functions
firebase deploy --only functions

# Deploy function tertentu
firebase deploy --only functions:createMidtransTransaction
```

## Pengujian Lokal dengan Emulator

```bash
# Dari folder ticket_booking_app/
firebase emulators:start --only functions

# Set config untuk emulator
firebase functions:config:set midtrans.server_key="SB-Mid-server-xxxx"
firebase functions:config:get > .runtimeconfig.json
```

> **Catatan:** Outbound network calls ke Midtrans API memerlukan Firebase **Blaze Plan** (pay-as-you-go).
> Untuk pengujian, gunakan Midtrans Sandbox yang tidak memerlukan transaksi nyata.
