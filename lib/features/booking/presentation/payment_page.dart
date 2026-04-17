import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/router/app_router.dart';
import '../domain/booking_provider.dart' show bookingRepositoryProvider;
import '../domain/payment_provider.dart';
/// Halaman pembayaran — menampilkan Midtrans Snap UI via WebView.
///
/// Alur:
/// 1. Muat data booking via [watchBookingProvider]
/// 2. Panggil Cloud Function `createMidtransTransaction` untuk mendapatkan snap_token
/// 3. Buka URL Midtrans Snap di WebView
/// 4. Pantau perubahan URL untuk mendeteksi hasil pembayaran
///
/// Route: `/pembayaran/:bookingId`
///
/// Requirements: 6.1, 6.2, 6.7
class PaymentPage extends ConsumerStatefulWidget {
  const PaymentPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  WebViewController? _webViewController;
  bool _webViewReady = false;
  bool _resultHandled = false;

  // ── URL Midtrans Snap ──────────────────────────────────────────────────

  /// Membangun URL Midtrans Snap dari snap_token.
  String _buildSnapUrl(String snapToken) {
    return 'https://app.sandbox.midtrans.com/snap/v2/vtweb/$snapToken';
  }

  // ── Inisialisasi WebView ───────────────────────────────────────────────

  void _initWebView(String snapToken) {
    if (_webViewReady) return;

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            _checkPaymentUrl(url);
          },
          onPageFinished: (url) {
            _checkPaymentUrl(url);
          },
          onNavigationRequest: (request) {
            _checkPaymentUrl(request.url);
            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            debugPrint('WebView error: ${error.description}');
          },
        ),
      )
      ..loadRequest(Uri.parse(_buildSnapUrl(snapToken)));

    setState(() {
      _webViewController = controller;
      _webViewReady = true;
    });
  }

  // ── Deteksi hasil pembayaran dari URL ──────────────────────────────────

  /// Memeriksa URL WebView untuk mendeteksi status pembayaran Midtrans.
  ///
  /// Midtrans Snap menambahkan query parameter `transaction_status` ke URL
  /// setelah pengguna menyelesaikan atau membatalkan pembayaran.
  void _checkPaymentUrl(String url) {
    if (_resultHandled) return;

    final uri = Uri.tryParse(url);
    if (uri == null) return;

    final status = uri.queryParameters['transaction_status'];

    if (status == 'settlement' || status == 'capture') {
      _handlePaymentResult(PaymentStatus.berhasil);
    } else if (status == 'pending') {
      _handlePaymentResult(PaymentStatus.tertunda);
    } else if (status == 'cancel' ||
        status == 'deny' ||
        status == 'expire' ||
        status == 'failure') {
      _handlePaymentResult(PaymentStatus.gagal);
    }

    // Deteksi redirect ke URL sukses/gagal kustom Midtrans
    final path = uri.path.toLowerCase();
    if (path.contains('/finish') || path.contains('/success')) {
      if (!_resultHandled) {
        _handlePaymentResult(PaymentStatus.berhasil);
      }
    } else if (path.contains('/unfinish') || path.contains('/error')) {
      if (!_resultHandled) {
        _handlePaymentResult(PaymentStatus.gagal);
      }
    }
  }

  /// Menangani hasil pembayaran.
  ///
  /// Jika [status] adalah [PaymentStatus.berhasil], navigasi ke halaman
  /// konfirmasi pembayaran. Untuk status lain, tampilkan dialog.
  void _handlePaymentResult(PaymentStatus status) {
    if (_resultHandled || !mounted) return;
    _resultHandled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (status == PaymentStatus.berhasil) {
        // Navigasi ke halaman konfirmasi pembayaran berhasil
        context.go('/pembayaran-berhasil/${widget.bookingId}');
      } else {
        _showPaymentResultDialog(status);
      }
    });
  }

  // ── Dialog hasil pembayaran ────────────────────────────────────────────
  //
  // Hanya dipanggil untuk status `tertunda` dan `gagal`.
  // Status `berhasil` ditangani dengan navigasi ke PaymentSuccessPage.

  void _showPaymentResultDialog(PaymentStatus status) {
    final (icon, color, title, message) = switch (status) {
      PaymentStatus.tertunda => (
          Icons.hourglass_empty,
          Colors.orange,
          'Pembayaran Tertunda',
          'Pembayaran Anda sedang diproses. Kami akan mengirimkan konfirmasi setelah pembayaran dikonfirmasi.',
        ),
      PaymentStatus.gagal => (
          Icons.cancel_outlined,
          Colors.red,
          'Pembayaran Gagal',
          'Pembayaran gagal atau dibatalkan. Silakan coba lagi atau pilih metode pembayaran lain.',
        ),
      // berhasil ditangani di _handlePaymentResult — tidak seharusnya sampai sini
      _ => (
          Icons.info_outline,
          Colors.blue,
          'Pembayaran',
          'Status pembayaran tidak diketahui.',
        ),
    };

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(icon, color: color, size: 48),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          if (status == PaymentStatus.gagal) ...[
            OutlinedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                // Reset agar pengguna bisa mencoba lagi
                setState(() {
                  _resultHandled = false;
                  _webViewReady = false;
                  _webViewController = null;
                });
                // Invalidate provider agar snap token dibuat ulang
                ref.invalidate(createMidtransSnapTokenProvider);
              },
              child: const Text('Coba Lagi'),
            ),
            const SizedBox(width: 8),
          ],
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.go(AppRoutes.beranda);
            },
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(watchBookingProvider(widget.bookingId));

    return bookingAsync.when(
      loading: () => const _LoadingScaffold(),
      error: (e, _) => _ErrorScaffold(
        message: 'Pemesanan tidak ditemukan.',
        onBack: () => context.go(AppRoutes.beranda),
      ),
      data: (booking) {
        // Mode demo: tampilkan halaman konfirmasi langsung tanpa Midtrans
        if (kDebugMode) {
          return _DemoPaymentPage(
            booking: booking,
            bookingId: widget.bookingId,
          );
        }

        // Mode produksi: gunakan Midtrans Snap via WebView
        final snapAsync = ref.watch(
          createMidtransSnapTokenProvider(booking),
        );

        return snapAsync.when(
          loading: () => const _LoadingScaffold(),
          error: (e, _) {
            final message = e.toString().replaceFirst('Exception: ', '');
            return _ErrorScaffold(
              message: 'Gagal memulai pembayaran: $message',
              onBack: () => context.go(AppRoutes.beranda),
            );
          },
          data: (snapResult) {
            if (!_webViewReady) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _initWebView(snapResult.snapToken);
              });
            }

            return Scaffold(
              appBar: AppBar(
                title: const Text('Pembayaran'),
                leading: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Tutup',
                  onPressed: () => _showCancelConfirmation(),
                ),
              ),
              body: Stack(
                children: [
                  if (_webViewReady && _webViewController != null)
                    WebViewWidget(controller: _webViewController!)
                  else
                    const _LoadingBody(),
                  if (!_webViewReady) const _LoadingBody(),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Dialog konfirmasi batal ────────────────────────────────────────────

  void _showCancelConfirmation() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Batalkan Pembayaran?',
          style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Apakah Anda yakin ingin membatalkan proses pembayaran? '
          'Pemesanan Anda akan tetap tersimpan selama 15 menit.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Lanjutkan Pembayaran'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.go(AppRoutes.beranda);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading scaffold — ditampilkan saat menunggu snap_token
// ---------------------------------------------------------------------------

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: const _LoadingBody(),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading body — indikator loading dengan pesan "Memproses pembayaran Anda..."
// ---------------------------------------------------------------------------

/// Indikator loading yang ditampilkan selama menunggu konfirmasi pembayaran.
///
/// Requirements: 6.7
class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: theme.colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 24),
              Semantics(
                label: 'Memproses pembayaran Anda',
                child: Text(
                  'Memproses pembayaran Anda...',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Mohon tunggu sebentar',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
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

// ---------------------------------------------------------------------------
// Error scaffold
// ---------------------------------------------------------------------------

class _ErrorScaffold extends StatelessWidget {
  const _ErrorScaffold({
    required this.message,
    required this.onBack,
  });

  final String message;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                message,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onBack,
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Demo payment page — hanya tersedia di debug mode
// ---------------------------------------------------------------------------

/// Halaman pembayaran demo yang bypass Midtrans.
/// Langsung konfirmasi pembayaran ke Firestore saat tombol ditekan.
class _DemoPaymentPage extends ConsumerStatefulWidget {
  const _DemoPaymentPage({
    required this.booking,
    required this.bookingId,
  });

  final dynamic booking;
  final String bookingId;

  @override
  ConsumerState<_DemoPaymentPage> createState() => _DemoPaymentPageState();
}

class _DemoPaymentPageState extends ConsumerState<_DemoPaymentPage> {
  bool _isProcessing = false;

  static final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  Future<void> _konfirmasiPembayaran() async {
    setState(() => _isProcessing = true);
    try {
      final repository = ref.read(bookingRepositoryProvider);
      await repository.confirmDemoPayment(widget.bookingId);
      if (mounted) {
        context.go('/pembayaran-berhasil/${widget.bookingId}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final booking = widget.booking;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.go(AppRoutes.beranda),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Banner mode demo
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade400),
              ),
              child: Row(
                children: [
                  Icon(Icons.bug_report_outlined, color: Colors.amber.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode Demo — Pembayaran tidak diproses secara nyata.',
                      style: TextStyle(
                        color: Colors.amber.shade900,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Ringkasan pemesanan
            Text('Ringkasan Pemesanan', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.eventName,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    _Row(label: 'Jenis Tiket', value: booking.ticketTypeName),
                    const SizedBox(height: 6),
                    _Row(label: 'Jumlah', value: '${booking.quantity} tiket'),
                    const SizedBox(height: 6),
                    _Row(label: 'Harga per Tiket', value: _currencyFormat.format(booking.pricePerTicket)),
                    const SizedBox(height: 6),
                    _Row(label: 'Biaya Layanan', value: _currencyFormat.format(booking.serviceFee)),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        Text(
                          _currencyFormat.format(booking.totalAmount),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Tombol konfirmasi
            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _konfirmasiPembayaran,
              icon: _isProcessing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline),
              label: Text(_isProcessing ? 'Memproses...' : 'Konfirmasi Pembayaran (Demo)'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _isProcessing ? null : () => context.go(AppRoutes.beranda),
              style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
