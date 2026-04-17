import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/local_seed_service.dart';

/// Halaman Pengaturan Developer — hanya tersedia pada build debug.
///
/// Menyediakan tombol "Muat Data Demo" yang memanggil Cloud Function
/// `seedDemoData` untuk mengisi Firestore dengan data dummy.
///
/// Requirements: 14.10
class DeveloperSettingsPage extends StatelessWidget {
  const DeveloperSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Halaman ini hanya boleh diakses pada build debug.
    if (!kDebugMode) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pengaturan Developer')),
        body: const Center(
          child: Text('Halaman ini hanya tersedia pada build debug.'),
        ),
      );
    }

    return const _DeveloperSettingsView();
  }
}

// ---------------------------------------------------------------------------
// Main view — stateful untuk mengelola loading state
// ---------------------------------------------------------------------------

class _DeveloperSettingsView extends StatefulWidget {
  const _DeveloperSettingsView();

  @override
  State<_DeveloperSettingsView> createState() => _DeveloperSettingsViewState();
}

class _DeveloperSettingsViewState extends State<_DeveloperSettingsView> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Developer'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // Header info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bug_report_outlined,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Mode Debug Aktif — Halaman ini tidak tersedia pada build produksi.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Section: Data Demo
          Text(
            'Data Demo',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Muat data dummy ke Firestore untuk keperluan pengujian. '
            'Data mencakup akun pengguna, acara, tiket, dan riwayat pemesanan.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 16),

          // Tombol Muat Data Demo
          Semantics(
            label: 'Muat Data Demo ke Firestore',
            button: true,
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : () => _muatDataDemo(context),
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: Text(_isLoading ? 'Memuat...' : 'Muat Data Demo'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Memanggil LocalSeedService untuk seed data demo langsung dari client.
  Future<void> _muatDataDemo(BuildContext context) async {
    setState(() => _isLoading = true);

    try {
      final exists = await LocalSeedService.instance.dataExists();

      if (exists) {
        if (!context.mounted) return;
        final timpa = await _tampilkanDialogKonfirmasi(context);
        if (timpa != true) {
          setState(() => _isLoading = false);
          return;
        }
        await LocalSeedService.instance.seed(force: true);
      } else {
        await LocalSeedService.instance.seed(force: false);
      }

      if (!context.mounted) return;
      _tampilkanHasil(context, true);
    } on FirebaseFunctionsException catch (e) {
      if (!context.mounted) return;
      _tampilkanError(context, e.message ?? 'Terjadi kesalahan pada server.');
    } catch (e) {
      if (!context.mounted) return;
      _tampilkanError(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Menampilkan dialog konfirmasi sebelum menimpa data yang sudah ada.
  /// Mengembalikan `true` jika pengguna memilih untuk menimpa.
  Future<bool?> _tampilkanDialogKonfirmasi(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi'),
        content: const Text('Data dummy sudah ada. Timpa data yang ada?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Timpa'),
          ),
        ],
      ),
    );
  }

  /// Menampilkan SnackBar sukses atau pesan sesuai hasil seeder.
  void _tampilkanHasil(BuildContext context, bool seeded) {
    final message = seeded
        ? 'Data dummy berhasil dimuat ke Firestore.'
        : 'Tidak ada data yang dimuat.';
    final color = seeded
        ? const Color(0xFF057A55)
        : Theme.of(context).colorScheme.outline;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Menampilkan SnackBar error.
  void _tampilkanError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Gagal: $message'),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
