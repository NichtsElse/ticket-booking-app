// ignore_for_file: lines_longer_than_80_chars

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:ticket_booking_app/core/exceptions/app_exception.dart';
import 'package:ticket_booking_app/features/auth/domain/auth_provider.dart';
import 'package:ticket_booking_app/features/auth/domain/auth_repository.dart';
import 'package:ticket_booking_app/features/auth/presentation/register_page.dart';
import 'package:ticket_booking_app/shared/models/enums.dart';
import 'package:ticket_booking_app/shared/models/user_model.dart';

// ---------------------------------------------------------------------------
// Mock AuthRepository
// ---------------------------------------------------------------------------

class MockAuthRepository implements AuthRepository {
  /// Jika diset, [registerWithEmail] akan melempar exception ini.
  Exception? registerError;

  /// Jika diset, [registerWithEmail] akan mengembalikan user ini.
  UserModel? registerResult;

  @override
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    if (registerError != null) throw registerError!;
    return registerResult ?? _dummyUser;
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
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
  id: 'user-456',
  name: 'Pengguna Baru',
  email: 'baru@email.com',
  phone: '081234567890',
  role: UserRole.pengguna,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

/// Membangun widget [RegisterPage] di dalam [ProviderScope] + [MaterialApp] +
/// [GoRouter] yang sudah dikonfigurasi untuk testing.
Widget buildRegisterPage(MockAuthRepository mockRepo) {
  final router = GoRouter(
    initialLocation: '/daftar',
    routes: [
      GoRoute(
        path: '/masuk',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('Halaman Masuk')),
        ),
      ),
      GoRoute(
        path: '/daftar',
        builder: (_, __) => const RegisterPage(),
      ),
      GoRoute(
        path: '/beranda',
        builder: (_, __) => const Scaffold(
          body: Center(child: Text('Beranda')),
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

/// Indeks TextFormField di RegisterPage:
/// 0 = Nama Lengkap
/// 1 = Email
/// 2 = Nomor Telepon
/// 3 = Kata Sandi
/// 4 = Konfirmasi Kata Sandi
const _kIndexNama = 0;
const _kIndexEmail = 1;
const _kIndexTelepon = 2;
const _kIndexPassword = 3;
const _kIndexConfirmPassword = 4;

/// Mengisi semua field form registrasi dengan nilai valid secara default,
/// kecuali field yang di-override oleh parameter.
Future<void> fillRegisterForm(
  WidgetTester tester, {
  String name = 'Pengguna Test',
  String email = 'test@email.com',
  String phone = '081234567890',
  String password = 'password123',
  String confirmPassword = 'password123',
}) async {
  final fields = tester.widgetList<TextFormField>(find.byType(TextFormField)).toList();

  await tester.enterText(find.byWidget(fields[_kIndexNama]), name);
  await tester.enterText(find.byWidget(fields[_kIndexEmail]), email);
  await tester.enterText(find.byWidget(fields[_kIndexTelepon]), phone);
  await tester.enterText(find.byWidget(fields[_kIndexPassword]), password);
  await tester.enterText(find.byWidget(fields[_kIndexConfirmPassword]), confirmPassword);
}

/// Scroll ke bawah dan tekan tombol Daftar.
Future<void> scrollAndTapDaftar(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Daftar'));
  await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('RegisterPage — Validasi Kata Sandi', () {
    testWidgets(
      'menampilkan error "Kata sandi minimal 8 karakter." saat kata sandi < 8 karakter',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Isi form dengan kata sandi pendek (< 8 karakter)
        await fillRegisterForm(
          tester,
          password: 'abc123', // hanya 6 karakter
          confirmPassword: 'abc123',
        );

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump();

        // Harus muncul pesan error kata sandi pendek
        expect(find.text('Kata sandi minimal 8 karakter.'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'menampilkan error "Konfirmasi kata sandi tidak cocok." saat konfirmasi tidak sesuai',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Isi form dengan konfirmasi kata sandi yang berbeda
        await fillRegisterForm(
          tester,
          password: 'password123',
          confirmPassword: 'passwordbeda',
        );

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump();

        // Harus muncul pesan error konfirmasi tidak cocok
        expect(
          find.text('Konfirmasi kata sandi tidak cocok.'),
          findsOneWidget,
        );
      },
    );
  });

  group('RegisterPage — Validasi Nomor Telepon', () {
    testWidgets(
      'menampilkan error format telepon saat nomor tidak diawali 08',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Isi form dengan nomor telepon format salah
        await fillRegisterForm(tester, phone: '62812345678');

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump();

        // Harus muncul pesan error format telepon
        expect(
          find.text(
            'Format nomor telepon tidak valid. Gunakan format: 08xxxxxxxxxx.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'menampilkan error format telepon saat nomor terlalu pendek',
      (tester) async {
        final mockRepo = MockAuthRepository();
        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Nomor terlalu pendek (kurang dari 10 digit)
        await fillRegisterForm(tester, phone: '0812345');

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump();

        // Harus muncul pesan error format telepon
        expect(
          find.text(
            'Format nomor telepon tidak valid. Gunakan format: 08xxxxxxxxxx.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('RegisterPage — Validasi Email Duplikat', () {
    testWidgets(
      'menampilkan SnackBar error saat email sudah terdaftar (mock repository)',
      (tester) async {
        final mockRepo = MockAuthRepository()
          ..registerError = const EmailAlreadyInUseException();

        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Isi form dengan data valid
        await fillRegisterForm(tester, email: 'sudahterdaftar@email.com');

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump(); // mulai async
        await tester.pump(const Duration(milliseconds: 100)); // selesai async

        // Harus muncul SnackBar dengan pesan email sudah terdaftar
        expect(
          find.text(
            'Email sudah terdaftar. Silakan gunakan email lain atau masuk dengan akun yang ada.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('RegisterPage — Alur Registrasi Berhasil', () {
    testWidgets(
      'menampilkan dialog verifikasi email dan navigasi ke beranda setelah registrasi berhasil',
      (tester) async {
        final mockRepo = MockAuthRepository()..registerResult = _dummyUser;

        await tester.pumpWidget(buildRegisterPage(mockRepo));
        await tester.pumpAndSettle();

        // Isi form dengan data valid
        await fillRegisterForm(tester);

        // Scroll dan tekan tombol Daftar
        await scrollAndTapDaftar(tester);
        await tester.pump(); // mulai async
        await tester.pump(const Duration(milliseconds: 100)); // selesai async

        // Harus muncul dialog verifikasi email
        expect(find.text('Verifikasi Email'), findsOneWidget);
        expect(find.text('Mengerti'), findsOneWidget);

        // Tutup dialog
        await tester.tap(find.text('Mengerti'));
        await tester.pumpAndSettle();

        // Harus berpindah ke halaman beranda
        expect(find.text('Beranda'), findsOneWidget);
      },
    );
  });
}
