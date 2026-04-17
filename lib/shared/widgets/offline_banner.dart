import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/connectivity_provider.dart';

/// Banner yang ditampilkan saat perangkat tidak memiliki koneksi internet.
///
/// Widget ini memantau [connectivityProvider] dan secara otomatis:
/// - Menampilkan banner "Tidak ada koneksi internet. Beberapa fitur mungkin
///   tidak tersedia." saat offline.
/// - Menyembunyikan banner saat koneksi kembali tersambung.
///
/// Gunakan sebagai wrapper di atas konten utama aplikasi:
/// ```dart
/// Column(
///   children: [
///     const OfflineBanner(),
///     Expanded(child: child),
///   ],
/// )
/// ```
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivityAsync = ref.watch(connectivityProvider);

    return connectivityAsync.when(
      data: (isOnline) {
        if (isOnline) return const SizedBox.shrink();
        return _buildBanner(context);
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildBanner(BuildContext context) {
    return Semantics(
      label: 'Tidak ada koneksi internet. Beberapa fitur mungkin tidak tersedia.',
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          color: const Color(0xFFD97706), // Amber 600 — warning colour
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                color: Colors.white,
                size: 18,
                semanticLabel: 'Ikon tidak ada koneksi',
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tidak ada koneksi internet. Beberapa fitur mungkin tidak tersedia.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
