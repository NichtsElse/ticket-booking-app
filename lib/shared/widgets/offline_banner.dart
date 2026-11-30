import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/connectivity_provider.dart';

/// Banner yang ditampilkan saat perangkat tidak memiliki koneksi internet.
/// Memenuhi WCAG AA (>= 5.0:1) serta aman terhadap notch/status bar.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(connectivityProvider).valueOrNull ?? true;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      child: isOnline
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              label:
                  'Tidak ada koneksi internet. Beberapa fitur mungkin tidak tersedia.',
              child: Material(
                color: const Color(0xFF92400E), // Amber 800 — kontras > 6:1 dengan putih
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Tidak ada koneksi internet. Tiket tersimpan tetap dapat dibuka secara offline.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}
