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
import '../../features/events/presentation/event_detail_page.dart';
import '../../features/events/presentation/home_page.dart';
import '../../features/events/presentation/search_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/developer/presentation/developer_settings_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/organizer/presentation/create_event_page.dart';
import '../../features/organizer/presentation/manage_event_page.dart';
import '../../features/organizer/presentation/organizer_dashboard_page.dart';
import '../../features/organizer/presentation/qr_scanner_page.dart';
import '../../features/tickets/presentation/my_tickets_page.dart';
import '../../features/tickets/presentation/ticket_detail_page.dart';
import '../../shared/models/enums.dart';

part 'app_router.g.dart';

// ---------------------------------------------------------------------------
// Route paths
// ---------------------------------------------------------------------------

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

// ---------------------------------------------------------------------------
// Route classification helpers
// ---------------------------------------------------------------------------

/// Rute yang dapat diakses tanpa autentikasi.
final _publicRoutes = {
  AppRoutes.masuk,
  AppRoutes.daftar,
  AppRoutes.lupaKataSandi,
  if (kDebugMode) AppRoutes.pengaturanDeveloper,
};

/// Mengembalikan `true` jika [location] adalah rute publik (tidak perlu login).
bool _isPublicRoute(String location) {
  return _publicRoutes.any((route) => location.startsWith(route));
}

/// Mengembalikan `true` jika [location] adalah rute khusus penyelenggara.
bool _isOrganizerRoute(String location) {
  // Cek prefix untuk rute dengan parameter path
  if (location.startsWith('/penyelenggara')) return true;
  if (location.startsWith(AppRoutes.pemindaiQr)) return true;
  return false;
}

// ---------------------------------------------------------------------------
// Router provider
// ---------------------------------------------------------------------------

/// Provider GoRouter dengan AuthGuard terintegrasi.
///
/// Router ini:
/// - Melindungi semua rute kecuali `/masuk`, `/daftar`, `/lupa-kata-sandi`
/// - Meredirect pengguna yang belum login ke `/masuk`
/// - Meredirect pengguna yang sudah login dari halaman auth ke `/beranda`
/// - Meredirect pengguna non-penyelenggara dari rute penyelenggara ke `/beranda`
/// - Otomatis di-rebuild saat status autentikasi berubah via [refreshListenable]
@riverpod
GoRouter appRouter(AppRouterRef ref) {
  // Notifier yang digunakan untuk memicu refresh router saat auth state berubah
  final authNotifier = _AuthStateNotifier();

  // Listen ke authStateProvider agar router di-refresh saat auth state berubah
  ref.listen(authStateProvider, (_, __) {
    authNotifier.notifyListeners();
  });

  return GoRouter(
    initialLocation: AppRoutes.beranda,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final authValue = ref.read(authStateProvider);
      final location = state.matchedLocation;

      // Selama auth state masih loading, jangan redirect
      if (authValue.isLoading) return null;

      final user = authValue.valueOrNull;
      final isLoggedIn = user != null;
      final isPublic = _isPublicRoute(location);

      // 1. Pengguna belum login dan mengakses rute protected → redirect ke /masuk
      if (!isLoggedIn && !isPublic) {
        return AppRoutes.masuk;
      }

      // 2. Pengguna sudah login dan mengakses rute publik (masuk/daftar/lupa-kata-sandi)
      //    → redirect ke /beranda
      //    Kecuali halaman developer settings (boleh diakses kapan saja di debug mode)
      if (isLoggedIn && isPublic && location != AppRoutes.pengaturanDeveloper) {
        return AppRoutes.beranda;
      }

      // 3. Pengguna login tapi bukan penyelenggara dan mengakses rute penyelenggara
      //    → redirect ke /beranda
      if (isLoggedIn && _isOrganizerRoute(location)) {
        final isPenyelenggara = user.role == UserRole.penyelenggara ||
            user.role == UserRole.admin;
        if (!isPenyelenggara) {
          return AppRoutes.beranda;
        }
      }

      // Tidak ada redirect — lanjutkan ke rute yang diminta
      return null;
    },
    routes: [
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
      GoRoute(
        path: AppRoutes.beranda,
        name: 'beranda',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.cari,
        name: 'cari',
        builder: (context, state) => const SearchPage(),
      ),
      GoRoute(
        path: AppRoutes.acara,
        name: 'acara',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return EventDetailPage(eventId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.keranjang,
        name: 'keranjang',
        builder: (context, state) => const CartPage(),
      ),
      GoRoute(
        path: AppRoutes.checkout,
        name: 'checkout',
        builder: (context, state) {
          final bookingId = state.pathParameters['bookingId']!;
          return CheckoutPage(bookingId: bookingId);
        },
      ),
      GoRoute(
        path: AppRoutes.pembayaran,
        name: 'pembayaran',
        builder: (context, state) {
          final bookingId = state.pathParameters['bookingId']!;
          return PaymentPage(bookingId: bookingId);
        },
      ),
      GoRoute(
        path: AppRoutes.pembayaranBerhasil,
        name: 'pembayaran-berhasil',
        builder: (context, state) {
          final bookingId = state.pathParameters['bookingId']!;
          return PaymentSuccessPage(bookingId: bookingId);
        },
      ),
      GoRoute(
        path: AppRoutes.tiketSaya,
        name: 'tiket-saya',
        builder: (context, state) => const MyTicketsPage(),
      ),
      GoRoute(
        path: AppRoutes.tiket,
        name: 'tiket',
        builder: (context, state) {
          final ticketId = state.pathParameters['ticketId']!;
          return TicketDetailPage(bookingId: ticketId);
        },
      ),
      GoRoute(
        path: AppRoutes.profil,
        name: 'profil',
        builder: (context, state) => const ProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.notifikasi,
        name: 'notifikasi',
        builder: (context, state) => const NotificationsPage(),
      ),
      GoRoute(
        path: AppRoutes.penyelenggara,
        name: 'penyelenggara',
        builder: (context, state) => const OrganizerDashboardPage(),
      ),
      GoRoute(
        path: AppRoutes.buatAcara,
        name: 'buat-acara',
        builder: (context, state) => const CreateEventPage(),
      ),
      GoRoute(
        path: AppRoutes.kelolaAcara,
        name: 'kelola-acara',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ManageEventPage(eventId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.pemindaiQr,
        name: 'pemindai-qr',
        builder: (context, state) => const QRScannerPage(),
      ),
      GoRoute(
        path: AppRoutes.pengaturanDeveloper,
        name: 'pengaturan-developer',
        builder: (context, state) => const DeveloperSettingsPage(),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Auth state notifier — digunakan sebagai refreshListenable untuk GoRouter
// ---------------------------------------------------------------------------

/// [ChangeNotifier] ringan yang memicu refresh GoRouter saat auth state berubah.
///
/// GoRouter memerlukan [Listenable] untuk `refreshListenable`. Kelas ini
/// menjembatani Riverpod [authStateProvider] dengan mekanisme listener GoRouter.
class _AuthStateNotifier extends ChangeNotifier {
  @override
  void notifyListeners() => super.notifyListeners();
}

