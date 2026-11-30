import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/services/ticket_verification_service.dart';
import '../../auth/domain/auth_provider.dart';

/// Halaman pemindai QR Code tiket untuk penyelenggara di pintu masuk,
/// dilengkapi kontrol lampu kilat, flip kamera, dan input kode manual.
class QRScannerPage extends ConsumerStatefulWidget {
  const QRScannerPage({super.key});

  @override
  ConsumerState<QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends ConsumerState<QRScannerPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _isVerifying = false;
  bool _torchEnabled = false;
  String? _lastScannedCode;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isVerifying) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.trim().isEmpty) return;
    if (code == _lastScannedCode) return;

    await _verifyCode(code);
  }

  Future<void> _verifyCode(String rawCode) async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() {
      _isVerifying = true;
      _lastScannedCode = rawCode;
    });

    await HapticFeedback.mediumImpact();

    final service = ref.read(ticketVerificationServiceProvider);
    final result = await service.verifyTicket(
      ticketCode: rawCode,
      scannerId: user.id,
      isAdminScanner: user.role == UserRole.admin,
    );

    if (!mounted) return;
    await _showVerificationDialog(result);

    if (mounted) {
      setState(() {
        _isVerifying = false;
        _lastScannedCode = null;
      });
    }
  }

  Future<void> _openManualInput() async {
    final controller = TextEditingController();
    final submitted = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Verifikasi Kode Tiket Manual',
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Masukkan kode tiket (mis. TIX-SW2026-A101 atau UUID) untuk memvalidasi.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                decoration: const InputDecoration(
                  labelText: 'Kode Tiket',
                  hintText: 'Tempel atau ketik kode tiket',
                  prefixIcon: Icon(Icons.qr_code_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () =>
                      Navigator.of(ctx).pop(controller.text.trim()),
                  child: const Text('Verifikasi Tiket'),
                ),
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (submitted != null && submitted.isNotEmpty) {
      await _verifyCode(submitted);
    }
  }

  Future<void> _showVerificationDialog(VerificationResult result) async {
    final theme = Theme.of(context);
    final c = context.appColors;

    late final Color accentColor;
    late final Color headerBg;
    late final Color headerFg;
    late final IconData icon;
    late final String title;
    late final String subtitle;

    switch (result) {
      case TicketValid():
        accentColor = c.success;
        headerBg = c.successContainer;
        headerFg = c.onSuccessContainer;
        icon = Icons.check_circle_rounded;
        title = 'Tiket Valid — Silakan Masuk';
        subtitle = 'Tiket aktif dan telah ditandai sebagai sudah digunakan.';
      case TicketAlreadyUsed(:final ticket):
        accentColor = c.warning;
        headerBg = c.warningContainer;
        headerFg = c.onWarningContainer;
        icon = Icons.warning_amber_rounded;
        title = 'Tiket Sudah Digunakan';
        subtitle = ticket.usedAt != null
            ? 'Sudah dipindai pada ${AppFormatters.formatDate(ticket.usedAt!)}.'
            : 'Tiket ini sudah pernah dipindai sebelumnya.';
      case TicketCancelled():
        accentColor = c.danger;
        headerBg = c.dangerContainer;
        headerFg = c.onDangerContainer;
        icon = Icons.block_rounded;
        title = 'Tiket Dibatalkan';
        subtitle = 'Tiket ini telah dibatalkan dan tidak berlaku lagi.';
      case TicketNotFound():
        accentColor = c.danger;
        headerBg = c.dangerContainer;
        headerFg = c.onDangerContainer;
        icon = Icons.cancel_rounded;
        title = 'Tiket Tidak Ditemukan';
        subtitle = 'Kode QR tidak terdaftar di sistem TiketKu.';
      case VerificationError(:final message):
        accentColor = c.danger;
        headerBg = c.dangerContainer;
        headerFg = c.onDangerContainer;
        icon = Icons.error_outline_rounded;
        title = 'Gagal Memverifikasi';
        subtitle = message;
    }

    final ticket = switch (result) {
      TicketValid(:final ticket) => ticket,
      TicketAlreadyUsed(:final ticket) => ticket,
      TicketCancelled(:final ticket) => ticket,
      _ => null,
    };

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              color: headerBg,
              child: Column(
                children: [
                  Icon(icon, size: 48, color: accentColor),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: headerFg,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(color: headerFg),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            if (ticket != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Column(
                  children: [
                    _ScanInfoRow(label: 'Acara', value: ticket.eventName),
                    _ScanInfoRow(label: 'Jenis Tiket', value: ticket.ticketTypeName),
                    if (ticket.seatNumber != null)
                      _ScanInfoRow(label: 'Kursi', value: ticket.seatNumber!),
                    _ScanInfoRow(label: 'Kode', value: ticket.code),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Pindai Berikutnya'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pemindai QR Tiket'),
        actions: [
          IconButton(
            tooltip: 'Input kode manual',
            onPressed: _openManualInput,
            icon: const Icon(Icons.keyboard_alt_outlined),
          ),
          if (!kIsWeb) ...[
            IconButton(
              tooltip: _torchEnabled ? 'Matikan lampu kilat' : 'Nyalakan lampu kilat',
              onPressed: () {
                _scannerController.toggleTorch();
                setState(() => _torchEnabled = !_torchEnabled);
              },
              icon: Icon(
                _torchEnabled ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              ),
            ),
            IconButton(
              tooltip: 'Ganti kamera',
              onPressed: () => _scannerController.switchCamera(),
              icon: const Icon(Icons.cameraswitch_outlined),
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.no_photography_outlined,
                          size: 56,
                          color: cs.primary,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Kamera Tidak Tersedia',
                          style: theme.textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pastikan izin kamera diaktifkan, atau verifikasi tiket menggunakan kode manual.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: context.appColors.mutedText,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _openManualInput,
                            icon: const Icon(Icons.keyboard_alt_outlined),
                            label: const Text('Input Kode Tiket Manual'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _scannerController.start(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Coba Kamera Lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          // ── Overlay Bingkai Scan & Tombol Input Manual ──────────────────
          IgnorePointer(
            ignoring: true,
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final boxSize =
                      (constraints.biggest.shortestSide * 0.62).clamp(180.0, 270.0);
                  return Container(
                    width: boxSize,
                    height: boxSize,
                    decoration: BoxDecoration(
                      border: Border.all(color: cs.primary, width: 3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  );
                },
              ),
            ),
          ),

          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ElevatedButton.icon(
                    onPressed: _isVerifying ? null : _openManualInput,
                    icon: const Icon(Icons.keyboard_alt_outlined),
                    label: const Text('Input Kode Tiket Manual'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _ScanInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.appColors.mutedText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
