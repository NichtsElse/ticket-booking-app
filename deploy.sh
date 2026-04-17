#!/bin/bash
# =============================================================================
# deploy.sh — Script CI/CD untuk Build Web dan Deploy ke Firebase Hosting
#
# Deskripsi:
#   Script ini melakukan build aplikasi Flutter untuk platform web dan
#   mendeploy hasilnya ke Firebase Hosting secara otomatis.
#
# Cara penggunaan:
#   chmod +x deploy.sh
#   ./deploy.sh
#
# Prasyarat:
#   - Flutter SDK sudah terinstal dan ada di PATH
#   - Firebase CLI sudah terinstal (npm install -g firebase-tools)
#   - Sudah login ke Firebase CLI (firebase login)
#   - File firebase.json dan .firebaserc sudah dikonfigurasi
# =============================================================================

# Hentikan script jika ada perintah yang gagal
set -e

# Warna untuk output terminal
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color (reset warna)

# Fungsi untuk menampilkan pesan dengan timestamp
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') — $1"
}

log_success() {
    echo -e "${GREEN}[SUKSES]${NC} $(date '+%Y-%m-%d %H:%M:%S') — $1"
}

log_warning() {
    echo -e "${YELLOW}[PERINGATAN]${NC} $(date '+%Y-%m-%d %H:%M:%S') — $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') — $1"
}

# Fungsi yang dipanggil saat script gagal
handle_error() {
    log_error "Script gagal pada baris $1. Proses deploy dibatalkan."
    exit 1
}

# Tangkap error dan tampilkan nomor baris
trap 'handle_error $LINENO' ERR

# =============================================================================
# MULAI PROSES DEPLOY
# =============================================================================

echo ""
echo "============================================================"
echo "  Aplikasi Pemesanan Tiket — Build & Deploy ke Firebase"
echo "============================================================"
echo ""

# Pindah ke direktori script ini berada (direktori ticket_booking_app)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
log_info "Direktori kerja: $SCRIPT_DIR"

# -----------------------------------------------------------------------------
# LANGKAH 1: Verifikasi prasyarat
# -----------------------------------------------------------------------------
log_info "Memeriksa prasyarat..."

# Periksa Flutter SDK
if ! command -v flutter &> /dev/null; then
    log_error "Flutter SDK tidak ditemukan. Pastikan Flutter sudah terinstal dan ada di PATH."
    exit 1
fi

# Periksa Firebase CLI
if ! command -v firebase &> /dev/null; then
    log_error "Firebase CLI tidak ditemukan. Instal dengan: npm install -g firebase-tools"
    exit 1
fi

# Tampilkan versi Flutter
FLUTTER_VERSION=$(flutter --version --machine 2>/dev/null | grep '"frameworkVersion"' | sed 's/.*: "\(.*\)".*/\1/' || flutter --version 2>&1 | head -1)
log_info "Flutter terdeteksi: $FLUTTER_VERSION"

log_success "Semua prasyarat terpenuhi."

# -----------------------------------------------------------------------------
# LANGKAH 2: Instal dependensi Flutter
# -----------------------------------------------------------------------------
log_info "Menginstal dependensi Flutter (flutter pub get)..."

flutter pub get

log_success "Dependensi Flutter berhasil diinstal."

# -----------------------------------------------------------------------------
# LANGKAH 3: Generate kode (Riverpod, Hive, dll)
# -----------------------------------------------------------------------------
log_info "Menjalankan code generation (build_runner)..."
log_info "Ini mungkin memerlukan beberapa menit..."

dart run build_runner build --delete-conflicting-outputs

log_success "Code generation selesai."

# -----------------------------------------------------------------------------
# LANGKAH 4: Build Flutter untuk platform Web (mode release)
# -----------------------------------------------------------------------------
log_info "Membangun aplikasi Flutter untuk Web (mode release)..."
log_info "Output akan disimpan di: build/web/"

flutter build web --release

# Verifikasi output build ada
if [ ! -d "build/web" ]; then
    log_error "Direktori build/web tidak ditemukan setelah proses build."
    exit 1
fi

if [ ! -f "build/web/index.html" ]; then
    log_error "File index.html tidak ditemukan di build/web. Build mungkin gagal."
    exit 1
fi

log_success "Build web berhasil. Output tersimpan di build/web/"

# Tampilkan ukuran output build
BUILD_SIZE=$(du -sh build/web 2>/dev/null | cut -f1 || echo "tidak diketahui")
log_info "Ukuran output build: $BUILD_SIZE"

# -----------------------------------------------------------------------------
# LANGKAH 5: Deploy ke Firebase Hosting
# -----------------------------------------------------------------------------
log_info "Mendeploy ke Firebase Hosting..."

firebase deploy --only hosting

log_success "Deploy ke Firebase Hosting berhasil!"

# =============================================================================
# SELESAI
# =============================================================================

echo ""
echo "============================================================"
echo -e "  ${GREEN}Deploy berhasil diselesaikan!${NC}"
echo "============================================================"
echo ""
log_info "Aplikasi sudah tersedia di Firebase Hosting."
log_info "Jalankan 'firebase open hosting:site' untuk membuka URL hosting."
echo ""
