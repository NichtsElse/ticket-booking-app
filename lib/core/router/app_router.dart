import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/domain/auth_provider.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/booking/presentation/cart_page.dart';
import '../../features/booking/presentation/checkout_page.dart';
import '../../features/booking/presentation/payment_page.dart';
import '../../features/booking/presentation/payment_success_page.dart';
import '../../features/developer/presentation/developer_settings_page.dart';
import '../../features/events/presentation/event_detail_page.dart';
import '../../features/events/presentation/home_page.dart';
import '../../features/events/presentation/search_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/organizer/presentation/create_event_page.dart';
import '../../features/organizer/presentation/manage_event_page.dart';
import '../../features/organizer/presentation/organizer_dashboard_page.dart';
import '../../features/organizer/presentation/qr_scanner_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/tickets/presentation/my_tickets_page.dart';
import '../../features/tickets/presentation/ticket_detail_page.dart';
import '../../shared/models/enums.dart';
import '../../shared/widgets/app_shell_scaffold.dart';

part 'app_router.g.dart';

class AppRoutes {
  static const String root = '/';
  static const String masuk = '/masuk';
  static const String daftar = '/daftar';
  static const String lupaKataSandi = '/lupa-kata-sandi';
  static const String beranda = '/beranda';
  static const String cari = '/cari';
  static const String acara = '/acara/:id';
  static const String keranjang = '/keranjang';
  static const String checkout = '/checkout/:bookingId';
  static const String pembayaran = '/pembayaran/:bookingId';
  static const String pembayaranBerhasil = '/pembayaran-berhasil/:bookingId';
  static const String tiketSaya = '/tiket-saya';
  static const String tiket = '/tiket/:ticketId';
  static const String profil = '/profil';
  static const String notifikasi = '/notifikasi';
  static const String penyelenggara = '/penyelenggara';
  static const String buatAcara = '/penyelenggara/buat-acara';
  static const String kelolaAcara = '/penyelenggara/acara/:id';
  static const String pemindaiQr = '/pemindai-qr';
  static const String pengaturanDeveloper = '/pengaturan-developer';
}

const _authOnlyRoutes = {
  AppRoutes.masuk,
  AppRoutes.daftar,
  AppRoutes.lupaKataSandi,
};

bool _isGuestAllowedRoute(String location) {
  if (_authOnlyRoutes.contains(location)) return true;
  if (location == AppRoutes.beranda ||
      location == AppRoutes.cari ||
      location == AppRoutes.tiketSaya ||
      location == AppRoutes.profil) {
    return true;
  }
  if (location.startsWith('/acara/')) return true;
  if (kDebugMode && location == AppRoutes.pengaturanDeveloper) return true;
  return false;
}

bool _isOrganizerRoute(String location) {
  return location.startsWith('/penyelenggara') ||
      location.startsWith(AppRoutes.pemindaiQr);
}

List<String>? _parseBatchIds(Uri uri) {
  final raw = uri.queryParameters['ids'];
  if (raw == null || raw.isEmpty) return null;
  final list = raw.split(',').where((s) => s.isNotEmpty).toList();
  return list.isEmpty ? null : list;
}

@Riverpod(keepAlive: true)
GoRouter appRouter(AppRouterRef ref) {
  final authNotifier = _AuthStateNotifier();

  ref.listen(authStateProvider, (_, __) {
    authNotifier.notifyListeners();
  });

  final router = GoRouter(
    initialLocation: AppRoutes.beranda,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final authValue = ref.read(authStateProvider);
      final location = state.matchedLocation;

      if (location == AppRoutes.root) {
        return AppRoutes.beranda;
      }

      if (!kDebugMode && location == AppRoutes.pengaturanDeveloper) {
        return AppRoutes.beranda;
      }

      if (authValue.isLoading) return null;

      final user = authValue.valueOrNull;
      final isLoggedIn = user != null;

      if (!isLoggedIn && !_isGuestAllowedRoute(location)) {
        return AppRoutes.masuk;
      }

      if (isLoggedIn && _authOnlyRoutes.contains(location)) {
        return AppRoutes.beranda;
      }

      if (isLoggedIn && _isOrganizerRoute(location)) {
        final isPenyelenggara = user.role == UserRole.penyelenggara ||
            user.role == UserRole.admin;
        if (!isPenyelenggara) {
          return AppRoutes.beranda;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.root,
        redirect: (_, __) => AppRoutes.beranda,
      ),
      GoRoute(
        path: AppRoutes.masuk,
        name: 'masuk',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.daftar,
        name: 'daftar',
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: AppRoutes.lupaKataSandi,
        name: 'lupa-kata-sandi',
        builder: (context, state) => const ForgotPasswordPage(),
      ),

      // ── Shell Navigasi Utama ────────────────────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShellScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.beranda,
                name: 'beranda',
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.cari,
                name: 'cari',
                builder: (context, state) => const SearchPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.tiketSaya,
                name: 'tiket-saya',
                builder: (context, state) => const MyTicketsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profil,
                name: 'profil',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.penyelenggara,
                name: 'penyelenggara',
                builder: (context, state) => const OrganizerDashboardPage(),
              ),
            ],
          ),
        ],
      ),

      // ── Rute Detail & Aksi ──────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.acara,
        name: 'acara',
        builder: (context, state) =>
            EventDetailPage(eventId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.keranjang,
        name: 'keranjang',
        builder: (context, state) => const CartPage(),
      ),
      GoRoute(
        path: AppRoutes.checkout,
        name: 'checkout',
        builder: (context, state) => CheckoutPage(
          bookingId: state.pathParameters['bookingId']!,
          batchIds: _parseBatchIds(state.uri),
        ),
      ),
      GoRoute(
        path: AppRoutes.pembayaran,
        name: 'pembayaran',
        builder: (context, state) => PaymentPage(
          bookingId: state.pathParameters['bookingId']!,
          batchIds: _parseBatchIds(state.uri),
        ),
      ),
      GoRoute(
        path: AppRoutes.pembayaranBerhasil,
        name: 'pembayaran-berhasil',
        builder: (context, state) => PaymentSuccessPage(
          bookingId: state.pathParameters['bookingId']!,
          batchIds: _parseBatchIds(state.uri),
        ),
      ),
      GoRoute(
        path: AppRoutes.tiket,
        name: 'tiket',
        builder: (context, state) =>
            TicketDetailPage(bookingId: state.pathParameters['ticketId']!),
      ),
      GoRoute(
        path: AppRoutes.notifikasi,
        name: 'notifikasi',
        builder: (context, state) => const NotificationsPage(),
      ),
      GoRoute(
        path: AppRoutes.buatAcara,
        name: 'buat-acara',
        builder: (context, state) => const CreateEventPage(),
      ),
      GoRoute(
        path: AppRoutes.kelolaAcara,
        name: 'kelola-acara',
        builder: (context, state) =>
            ManageEventPage(eventId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.pemindaiQr,
        name: 'pemindai-qr',
        builder: (context, state) => const QRScannerPage(),
      ),
      if (kDebugMode)
        GoRoute(
          path: AppRoutes.pengaturanDeveloper,
          name: 'pengaturan-developer',
          builder: (context, state) => const DeveloperSettingsPage(),
        ),
    ],
  );

  ref.onDispose(() {
    authNotifier.dispose();
    router.dispose();
  });

  return router;
}

class _AuthStateNotifier extends ChangeNotifier {
  @override
  void notifyListeners() => super.notifyListeners();
}
