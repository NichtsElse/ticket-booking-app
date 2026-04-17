// ignore_for_file: lines_longer_than_80_chars

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:ticket_booking_app/core/exceptions/app_exception.dart';
import 'package:ticket_booking_app/features/auth/domain/auth_provider.dart';
import 'package:ticket_booking_app/features/auth/domain/auth_repository.dart';
import 'package:ticket_booking_app/features/auth/presentation/login_page.dart';
import 'package:ticket_booking_app/shared/models/enums.dart';
import 'package:ticket_booking_app/shared/models/user_model.dart';

// ---------------------------------------------------------------------------
// Mock AuthRepository
// ---------------------------------------------------------------------------

class MockAuthRepository implements AuthRepository {
  /// Jika diset, [signInWithEmail] akan melempar exception ini.
  Exception? signInError;

  /// Jika diset, [signInWithEmail] akan mengembalikan user ini.
  UserModel? signInResult;

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    if (signInError != null) throw signInError!;
    return signInResult ?? _dummyUser;
  }

  @override
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    throw UnimplementedError();
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> signOut() async {}

  @override
  Stream<UserModel?> get authStateChanges => Stream.value(null);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

final _dummyUser = UserModel(
  id: 'user-123',
  name: 'Pengguna Test',
  email: 'test@email.com',
  phone: '081234567890',
  role: UserRole.pengguna,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

/// Membangun widget [LoginPage] di dalam [ProviderScope] + [MaterialApp] +
/// [GoRouter] yang sudah dikonfigurasi untuk testing.
Widget buildLoginPage(MockAuthRepository mockRepo) {
  final router = GoRouter(
    initialLocation: '/masuk',
    routes: [
      GoRoute(
        path: '/masuk',
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: '/beranda',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('Beranda')),
        ),
      ),
      GoRoute(
        path: '/daftar',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('Halaman Daftar')),
        ),
      ),
      GoRoute(
        path: '/lupa-kata-sandi',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('Lupa Kata Sandi')),
        ),
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(mockRepo),
      // authStateProvider mengembalikan null (belum login)
      authStateProvider.overrideWith((_) => Stream.value(null)),
    ],
    child: MaterialApp.router(
      routerConfig: router,
    ),
  );
}

/// Indeks TextFormField di LoginPage:
/// 0 = Email
/// 1 = Kata Sandi
const _kIndexEmail = 0;
const _kIndexPassword = 1;

/// Scroll ke tombol Masuk dan tekan.
Future<void> scrollAndTapMasuk(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Masuk'));
  await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('LoginPage — Validasi Form', () {
    testWidgets(
      'menampilkan error saat email kosong dan tombol Masuk ditekan',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildLoginPage(mockRepo));
        await tester.pumpAndSettle();

        final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

        // Kosongkan email, isi kata sandi
        await tester.enterText(find.byWidget(fields[_kIndexEmail]), '');
        await tester.enterText(find.byWidget(fields[_kIndexPassword]), 'password123');

        // Scroll dan tekan tombol Masuk
        await scrollAndTapMasuk(tester);
        await tester.pump();

        // Harus muncul pesan error email kosong
        expect(find.text('Email tidak boleh kosong.'), findsOneWidget);
      },
    );

    testWidgets(
      'menampilkan error saat kata sandi kosong dan tombol Masuk ditekan',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildLoginPage(mockRepo));
        await tester.pumpAndSettle();

        final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

        // Isi email, kosongkan kata sandi
        await tester.enterText(find.byWidget(fields[_kIndexEmail]), 'test@email.com');
        await tester.enterText(find.byWidget(fields[_kIndexPassword]), '');

        // Scroll dan tekan tombol Masuk
        await scrollAndTapMasuk(tester);
        await tester.pump();

        // Harus muncul pesan error kata sandi kosong
        expect(find.text('Kata sandi tidak boleh kosong.'), findsOneWidget);
      },
    );
  });

  group('LoginPage — Alur Login', () {
    testWidgets(
      'menampilkan SnackBar error saat kredensial tidak valid (mock repository)',
      (tester) async {
        final mockRepo = MockAuthRepository()
          ..signInError = const InvalidCredentialsException();

        await tester.pumpWidget(buildLoginPage(mockRepo));
        await tester.pumpAndSettle();

        final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

        // Isi form dengan kredensial
        await tester.enterText(find.byWidget(fields[_kIndexEmail]), 'salah@email.com');
        await tester.enterText(find.byWidget(fields[_kIndexPassword]), 'passwordsalah');

        // Scroll dan tekan tombol Masuk
        await scrollAndTapMasuk(tester);
        await tester.pump(); // mulai async
        await tester.pump(const Duration(milliseconds: 100)); // selesai async

        // Harus muncul SnackBar dengan pesan error
        expect(
          find.text(
            'Email atau kata sandi tidak valid. Silakan coba lagi.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'navigasi ke halaman beranda setelah login berhasil (mock repository)',
      (tester) async {
        final mockRepo = MockAuthRepository()..signInResult = _dummyUser;

        await tester.pumpWidget(buildLoginPage(mockRepo));
        await tester.pumpAndSettle();

        final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

        // Isi form dengan kredensial valid
        await tester.enterText(find.byWidget(fields[_kIndexEmail]), 'test@email.com');
        await tester.enterText(find.byWidget(fields[_kIndexPassword]), 'password123');

        // Scroll dan tekan tombol Masuk
        await scrollAndTapMasuk(tester);
        await tester.pump(); // mulai async
        await tester.pumpAndSettle(); // selesai navigasi

        // Harus berpindah ke halaman beranda
        expect(find.text('Beranda'), findsOneWidget);
      },
    );
  });
}
