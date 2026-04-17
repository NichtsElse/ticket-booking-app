import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../shared/models/ticket_model.dart';
import '../../../shared/services/ticket_verification_service.dart';

/// Halaman pemindai QR Code untuk verifikasi tiket di pintu masuk.
///
/// Dapat diakses dari panel penyelenggara melalui rute `/pemindai-qr`.
/// Menggunakan [MobileScanner] untuk memindai QR Code tiket dan
/// [TicketVerificationService] untuk memverifikasi ke Firestore.
///
/// Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6
class QRScannerPage extends StatefulWidget {
  const QRScannerPage({super.key});

  @override
  State<QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<QRScannerPage>
    with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  final TicketVerificationService _verificationService =
      TicketVerificationService();

  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      _controller.start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  // ── QR Detection ──────────────────────────────────────────────────────────

  /// Dipanggil saat QR Code berhasil terdeteksi oleh kamera.
  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null || code.isEmpty) return;

    setState(() => _isProcessing = true);
    _controller.stop();

    _verifyTicket(code);
  }

  /// Memverifikasi tiket ke Firestore dan menampilkan hasil.
  Future<void> _verifyTicket(String ticketCode) async {
    // Tampilkan loading sementara menunggu respons Firestore
    _showLoadingDialog();

    final scannerId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final result = await _verificationService.verifyTicket(
      ticketCode: ticketCode,
      scannerId: scannerId,
    );

    if (!mounted) return;

    // Tutup dialog loading
    Navigator.of(context).pop();

    // Tampilkan dialog hasil verifikasi
    switch (result) {
      case TicketValid(:final ticket):
        await _showValidTicketDialog(ticket);
      case TicketAlreadyUsed(:final ticket):
        await _showAlreadyUsedDialog(ticket);
      case TicketNotFound():
        await _showInvalidTicketDialog();
      case VerificationError(:final message):
        await _showErrorDialog(message);
    }

    if (mounted) {
      setState(() => _isProcessing = false);
      _controller.start();
    }
  }

  // ── Dialogs ───────────────────────────────────────────────────────────────

  void _showLoadingDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Expanded(
                child: Text('Memverifikasi tiket...'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Dialog untuk tiket valid — warna hijau.
  Future<void> _showValidTicketDialog(TicketModel ticket) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _VerificationResultDialog(
        type: _VerificationResultType.valid,
        title: 'Tiket Valid — Izinkan Masuk',
        icon: Icons.check_circle_rounded,
        iconColor: const Color(0xFF2E7D32),
        headerColor: const Color(0xFFE8F5E9),
        content: _TicketInfoContent(ticket: ticket),
        onScanAgain: () => Navigator.of(context).pop(),
      ),
    );
  }

  /// Dialog untuk tiket sudah digunakan — warna oranye/kuning.
  Future<void> _showAlreadyUsedDialog(TicketModel ticket) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _VerificationResultDialog(
        type: _VerificationResultType.alreadyUsed,
        title: 'Tiket Sudah Digunakan',
        icon: Icons.warning_rounded,
        iconColor: const Color(0xFFE65100),
        headerColor: const Color(0xFFFFF3E0),
        content: _AlreadyUsedContent(ticket: ticket),
        onScanAgain: () => Navigator.of(context).pop(),
      ),
    );
  }

  /// Dialog untuk tiket tidak valid — warna merah.
  Future<void> _showInvalidTicketDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _VerificationResultDialog(
        type: _VerificationResultType.invalid,
        title: 'Tiket Tidak Valid',
        icon: Icons.cancel_rounded,
        iconColor: const Color(0xFFC62828),
        headerColor: const Color(0xFFFFEBEE),
        content: const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Kode QR ini tidak terdaftar dalam sistem. '
            'Pastikan tiket yang dipindai adalah tiket resmi.',
            textAlign: TextAlign.center,
          ),
        ),
        onScanAgain: () => Navigator.of(context).pop(),
      ),
    );
  }

  /// Dialog untuk error teknis.
  Future<void> _showErrorDialog(String message) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Gagal Memverifikasi'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  // ── Torch ─────────────────────────────────────────────────────────────────

  void _toggleTorch() {
    _controller.toggleTorch();
    setState(() => _torchOn = !_torchOn);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Pemindai QR Code',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          Semantics(
            label: _torchOn ? 'Matikan senter' : 'Nyalakan senter',
            button: true,
            child: IconButton(
              icon: Icon(
                _torchOn ? Icons.flash_on : Icons.flash_off,
                color: _torchOn ? Colors.yellow : Colors.white,
              ),
              tooltip: _torchOn ? 'Matikan senter' : 'Nyalakan senter',
              onPressed: _toggleTorch,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── Kamera pemindai ────────────────────────────────────────────
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) {
              return _CameraErrorWidget(error: error);
            },
          ),

          // ── Overlay pemindai (viewfinder) ──────────────────────────────
          _ScannerOverlay(theme: theme),

          // ── Petunjuk di bagian bawah ───────────────────────────────────
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black87, Colors.transparent],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Arahkan kamera ke QR Code tiket',
                    child: Text(
                      'Arahkan kamera ke QR Code tiket',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pastikan QR Code berada di dalam bingkai',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tipe hasil verifikasi (untuk styling)
// ---------------------------------------------------------------------------

enum _VerificationResultType { valid, alreadyUsed, invalid }

// ---------------------------------------------------------------------------
// Dialog hasil verifikasi
// ---------------------------------------------------------------------------

/// Dialog generik untuk menampilkan hasil verifikasi tiket.
class _VerificationResultDialog extends StatelessWidget {
  const _VerificationResultDialog({
    required this.type,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.headerColor,
    required this.content,
    required this.onScanAgain,
  });

  final _VerificationResultType type;
  final String title;
  final IconData icon;
  final Color iconColor;
  final Color headerColor;
  final Widget content;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Header berwarna ──────────────────────────────────────────
          Container(
            width: double.infinity,
            color: headerColor,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              children: [
                Icon(icon, color: iconColor, size: 56),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),

          // ── Konten detail ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: content,
          ),

          // ── Tombol pindai lagi ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onScanAgain,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Pindai Lagi'),
                style: FilledButton.styleFrom(
                  backgroundColor: iconColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Konten info tiket valid
// ---------------------------------------------------------------------------

/// Menampilkan informasi pemegang tiket saat tiket valid.
class _TicketInfoContent extends StatelessWidget {
  const _TicketInfoContent({required this.ticket});

  final TicketModel ticket;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(
          label: 'Acara',
          value: ticket.eventName,
        ),
        _InfoRow(
          label: 'Jenis Tiket',
          value: ticket.ticketTypeName,
        ),
        if (ticket.seatNumber != null)
          _InfoRow(
            label: 'Nomor Kursi',
            value: ticket.seatNumber!,
          ),
        _InfoRow(
          label: 'Tanggal Acara',
          value: dateFormat.format(ticket.eventDate),
        ),
        _InfoRow(
          label: 'Lokasi',
          value: ticket.eventLocation,
        ),
        _InfoRow(
          label: 'Kode Tiket',
          value: ticket.code,
          isCode: true,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Konten tiket sudah digunakan
// ---------------------------------------------------------------------------

/// Menampilkan peringatan dan waktu penggunaan sebelumnya.
class _AlreadyUsedContent extends StatelessWidget {
  const _AlreadyUsedContent({required this.ticket});

  final TicketModel ticket;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMMM yyyy, HH:mm', 'id_ID');
    final usedAtText = ticket.usedAt != null
        ? dateFormat.format(ticket.usedAt!)
        : 'Waktu tidak tersedia';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoRow(label: 'Acara', value: ticket.eventName),
        _InfoRow(label: 'Jenis Tiket', value: ticket.ticketTypeName),
        if (ticket.seatNumber != null)
          _InfoRow(label: 'Nomor Kursi', value: ticket.seatNumber!),
        _InfoRow(
          label: 'Digunakan Pada',
          value: usedAtText,
          valueColor: const Color(0xFFE65100),
        ),
        _InfoRow(
          label: 'Kode Tiket',
          value: ticket.code,
          isCode: true,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Row info tiket
// ---------------------------------------------------------------------------

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isCode = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isCode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? Colors.black87,
                fontFamily: isCode ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Overlay viewfinder
// ---------------------------------------------------------------------------

/// Widget overlay yang menampilkan bingkai pemindai di tengah layar.
class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OverlayPainter(
        borderColor: theme.colorScheme.primary,
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// [CustomPainter] yang menggambar area gelap di luar bingkai pemindai
/// dan sudut-sudut bingkai berwarna primer.
class _OverlayPainter extends CustomPainter {
  _OverlayPainter({required this.borderColor});

  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double scanAreaSize = 260.0;
    const double cornerLength = 28.0;
    const double cornerWidth = 4.0;
    const double cornerRadius = 4.0;

    final centerX = size.width / 2;
    final centerY = size.height / 2;

    final scanRect = Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: scanAreaSize,
      height: scanAreaSize,
    );

    // Gambar overlay gelap di luar area pemindai
    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.55);
    final fullRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final overlayPath = Path()
      ..addRect(fullRect)
      ..addRRect(
        RRect.fromRectAndRadius(scanRect, const Radius.circular(cornerRadius)),
      )
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(overlayPath, overlayPaint);

    // Gambar sudut-sudut bingkai
    final cornerPaint = Paint()
      ..color = borderColor
      ..strokeWidth = cornerWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final l = scanRect.left;
    final t = scanRect.top;
    final r = scanRect.right;
    final b = scanRect.bottom;

    // Sudut kiri atas
    canvas.drawPath(
      Path()
        ..moveTo(l, t + cornerLength)
        ..lineTo(l, t + cornerRadius)
        ..arcToPoint(Offset(l + cornerRadius, t),
            radius: const Radius.circular(cornerRadius))
        ..lineTo(l + cornerLength, t),
      cornerPaint,
    );

    // Sudut kanan atas
    canvas.drawPath(
      Path()
        ..moveTo(r - cornerLength, t)
        ..lineTo(r - cornerRadius, t)
        ..arcToPoint(Offset(r, t + cornerRadius),
            radius: const Radius.circular(cornerRadius))
        ..lineTo(r, t + cornerLength),
      cornerPaint,
    );

    // Sudut kiri bawah
    canvas.drawPath(
      Path()
        ..moveTo(l, b - cornerLength)
        ..lineTo(l, b - cornerRadius)
        ..arcToPoint(Offset(l + cornerRadius, b),
            radius: const Radius.circular(cornerRadius),
            clockwise: false)
        ..lineTo(l + cornerLength, b),
      cornerPaint,
    );

    // Sudut kanan bawah
    canvas.drawPath(
      Path()
        ..moveTo(r - cornerLength, b)
        ..lineTo(r - cornerRadius, b)
        ..arcToPoint(Offset(r, b - cornerRadius),
            radius: const Radius.circular(cornerRadius),
            clockwise: false)
        ..lineTo(r, b - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor;
}

// ---------------------------------------------------------------------------
// Widget error kamera
// ---------------------------------------------------------------------------

class _CameraErrorWidget extends StatelessWidget {
  const _CameraErrorWidget({required this.error});

  final MobileScannerException error;

  String get _errorMessage {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Izin kamera ditolak.\nBuka Pengaturan dan izinkan akses kamera untuk aplikasi ini.';
      case MobileScannerErrorCode.unsupported:
        return 'Perangkat ini tidak mendukung pemindaian QR Code.';
      default:
        return 'Gagal mengakses kamera.\nSilakan coba lagi.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.camera_alt_outlined,
                color: Colors.white54,
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
