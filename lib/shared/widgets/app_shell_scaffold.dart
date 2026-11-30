import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_provider.dart';
import '../../features/auth/domain/auth_provider.dart';
import '../../features/booking/domain/cart_provider.dart';
import '../../features/notifications/domain/notification_provider.dart';
import '../models/enums.dart';

/// Shell navigasi adaptif untuk halaman utama aplikasi:
/// - Lebar < 768px: Material 3 [NavigationBar] di bagian bawah
/// - Lebar >= 768px: Material 3 [NavigationRail] ramping 72px di sisi kiri
class AppShellScaffold extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShellScaffold({
    super.key,
    required this.navigationShell,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    final isOrganizer = user != null &&
        (user.role == UserRole.penyelenggara || user.role == UserRole.admin);
    final cartCount = ref.watch(cartProvider.select((c) => c.totalQuantity));
    final unreadNotifCount = user == null
        ? 0
        : ref
                .watch(userNotificationsProvider(user.id))
                .valueOrNull
                ?.where((n) => !n.isRead)
                .length ??
            0;

    final maxIndex = isOrganizer ? 4 : 3;
    final selectedIndex = navigationShell.currentIndex.clamp(0, maxIndex);

    final destinations = <_ShellDest>[
      const _ShellDest(
        label: 'Beranda',
        railLabel: 'Beranda',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      const _ShellDest(
        label: 'Jelajahi',
        railLabel: 'Jelajahi',
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
      ),
      const _ShellDest(
        label: 'Tiket Saya',
        railLabel: 'Tiket',
        icon: Icons.confirmation_number_outlined,
        selectedIcon: Icons.confirmation_number_rounded,
      ),
      const _ShellDest(
        label: 'Profil',
        railLabel: 'Profil',
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
      ),
      if (isOrganizer)
        const _ShellDest(
          label: 'Penyelenggara',
          railLabel: 'Kelola',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard_rounded,
        ),
    ];

    void onTap(int index) {
      navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 768;

    if (!useRail) {
      return Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onTap,
          destinations: destinations
              .map(
                (d) => NavigationDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
                  label: d.label,
                ),
              )
              .toList(),
        ),
      );
    }

    final theme = Theme.of(context);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: onTap,
            extended: false,
            minWidth: 72,
            groupAlignment: -0.85,
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Tooltip(
                message: 'TiketKu',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onTap(0),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: context.appColors.heroGradient,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.confirmation_number_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
            destinations: destinations
                .map(
                  (d) => NavigationRailDestination(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.railLabel),
                  ),
                )
                .toList(),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Keranjang',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => context.push(AppRoutes.keranjang),
                        icon: Badge.count(
                          count: cartCount,
                          isLabelVisible: cartCount > 0,
                          child: const Icon(Icons.shopping_cart_outlined),
                        ),
                      ),
                      const SizedBox(height: 2),
                      IconButton(
                        tooltip: 'Notifikasi',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => context.push(AppRoutes.notifikasi),
                        icon: Badge.count(
                          count: unreadNotifCount,
                          isLabelVisible: unreadNotifCount > 0,
                          child: const Icon(Icons.notifications_outlined),
                        ),
                      ),
                      const SizedBox(height: 2),
                      IconButton(
                        tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          final next = themeMode == ThemeMode.dark ||
                                  (themeMode == ThemeMode.system && isDark)
                              ? ThemeMode.light
                              : ThemeMode.dark;
                          ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(next);
                        },
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          VerticalDivider(width: 1, color: context.appColors.subtleBorder),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}

class _ShellDest {
  final String label;
  final String railLabel;
  final IconData icon;
  final IconData selectedIcon;

  const _ShellDest({
    required this.label,
    required this.railLabel,
    required this.icon,
    required this.selectedIcon,
  });
}
