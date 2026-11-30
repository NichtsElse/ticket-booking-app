import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../firebase_options.dart';
import '../../../shared/services/local_demo_store.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../../../shared/widgets/responsive_center.dart';
import '../../booking/domain/booking_provider.dart';
import '../../events/domain/event_provider.dart';

/// Halaman pengaturan developer (hanya tersedia pada mode debug).
class DeveloperSettingsPage extends ConsumerStatefulWidget {
  const DeveloperSettingsPage({super.key});

  @override
  ConsumerState<DeveloperSettingsPage> createState() =>
      _DeveloperSettingsPageState();
}

class _DeveloperSettingsPageState
    extends ConsumerState<DeveloperSettingsPage> {
  bool _isResetting = false;

  Future<void> _resetDemoData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Data Demo?'),
        content: const Text(
          'Semua perubahan lokal akan dikembalikan ke data awal (8 acara, 2 akun demo, dan sampel tiket).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isResetting = true);
    try {
      await LocalDemoStore.instance.resetAndReseed();
      await TicketCacheService().clearAll();
      ref.invalidate(featuredEventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(userBookingsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Data demo lokal berhasil direset ke kondisi awal.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isResetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDemoMode = ref.watch(isDemoModeProvider);
    final forceDemo = ref.watch(forceDemoModeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = context.appColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Developer')),
      body: ResponsiveCenter(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: c.infoContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: c.onInfoContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isDemoMode
                            ? 'Mode Aktif: Mode Demo Lokal (100% Gratis, tanpa langganan)'
                            : 'Mode Aktif: Firebase Spark Free Tier',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: c.onInfoContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    title: const Text('Gunakan Mode Demo Lokal'),
                    subtitle: Text(
                      DefaultFirebaseOptions.isConfigured
                          ? 'Matikan untuk memakai proyek Firebase Anda'
                          : 'Kredensial Firebase belum diset; Mode Demo wajib aktif',
                    ),
                    value: isDemoMode,
                    onChanged: DefaultFirebaseOptions.isConfigured
                        ? (val) => ref
                            .read(forceDemoModeProvider.notifier)
                            .setForceDemoMode(val)
                        : null,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.refresh_rounded, color: cs.primary),
                    title: const Text('Reset & Muat Ulang Data Demo'),
                    subtitle: const Text(
                      'Kembalikan 8 acara, kursi, dan tiket demo ke kondisi awal',
                    ),
                    trailing: _isResetting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: _isResetting ? null : _resetDemoData,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.cleaning_services_outlined, color: c.warning),
                    title: const Text('Bersihkan Cache Tiket Offline'),
                    subtitle: const Text('Hapus kotak penyimpanan Hive active_tickets'),
                    onTap: () async {
                      await TicketCacheService().clearAll();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cache tiket offline dibersihkan.'),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Uji Tema', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('Sistem'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Terang'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Gelap'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (sel) => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(sel.first),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: const Text('Buka Beranda'),
                    onTap: () => context.go(AppRoutes.beranda),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.qr_code_scanner_rounded),
                    title: const Text('Buka Pemindai QR'),
                    onTap: () => context.push(AppRoutes.pemindaiQr),
                  ),
                ],
              ),
            ),
            if (forceDemo && DefaultFirebaseOptions.isConfigured)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Firebase terkonfigurasi, namun Anda sedang memaksa Mode Demo Lokal.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
