import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/models/user_model.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';

part 'auth_provider.g.dart';

// ---------------------------------------------------------------------------
// Repository provider
// ---------------------------------------------------------------------------

/// Menyediakan instance [FirebaseAuthRepository].
///
/// Menggunakan implementasi default yang terhubung ke Firebase Auth dan
/// Firestore yang sudah diinisialisasi di [main.dart].
@riverpod
AuthRepository authRepository(AuthRepositoryRef ref) {
  return FirebaseAuthRepository();
}

// ---------------------------------------------------------------------------
// Auth state provider
// ---------------------------------------------------------------------------

/// Stream status autentikasi pengguna.
///
/// Mengembalikan [UserModel] jika pengguna sedang masuk, atau `null` jika
/// pengguna belum masuk / sudah keluar.
///
/// Digunakan oleh `AuthGuard` di router dan widget yang perlu mengetahui
/// status login pengguna saat ini.
@riverpod
Stream<UserModel?> authState(AuthStateRef ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository.authStateChanges;
}

// ---------------------------------------------------------------------------
// Auth notifier state
// ---------------------------------------------------------------------------

/// State untuk operasi autentikasi yang sedang berjalan.
class AuthNotifierState {
  const AuthNotifierState({
    this.isLoading = false,
    this.error,
    this.user,
  });

  final bool isLoading;
  final String? error;
  final UserModel? user;

  AuthNotifierState copyWith({
    bool? isLoading,
    String? error,
    UserModel? user,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthNotifierState(
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      user: clearUser ? null : (user ?? this.user),
    );
  }
}

// ---------------------------------------------------------------------------
// Auth notifier
// ---------------------------------------------------------------------------

/// StateNotifier yang mengelola operasi autentikasi:
/// login, registrasi, Google Sign-In, logout, dan reset kata sandi.
///
/// Setiap operasi menangkap [AppException] dan menyimpan pesan error ke state
/// sehingga UI dapat menampilkannya tanpa perlu try/catch di widget.
@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  AuthNotifierState build() => const AuthNotifierState();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  // ── Login ──────────────────────────────────────────────────────────────

  /// Masuk menggunakan email dan kata sandi.
  ///
  /// Melempar kembali exception agar halaman dapat menampilkan error via
  /// SnackBar atau dialog.
  Future<void> signInWithEmail(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.signInWithEmail(email, password);
      state = state.copyWith(isLoading: false, user: user);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ── Register ───────────────────────────────────────────────────────────

  /// Mendaftarkan pengguna baru dengan email, kata sandi, nama, dan telepon.
  ///
  /// Setelah berhasil, email verifikasi dikirim secara otomatis oleh
  /// [FirebaseAuthRepository.registerWithEmail].
  Future<void> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.registerWithEmail(
        email,
        password,
        name,
        phone,
      );
      state = state.copyWith(isLoading: false, user: user);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ── Google Sign-In ─────────────────────────────────────────────────────

  /// Masuk menggunakan akun Google.
  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.signInWithGoogle();
      state = state.copyWith(isLoading: false, user: user);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ── Sign Out ───────────────────────────────────────────────────────────

  /// Keluar dari akun dan menghapus sesi lokal.
  Future<void> signOut() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.signOut();
      state = const AuthNotifierState();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ── Password Reset ─────────────────────────────────────────────────────

  /// Mengirimkan tautan reset kata sandi ke alamat email yang diberikan.
  Future<void> sendPasswordResetEmail(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  // ── Send Email Verification ────────────────────────────────────────────

  /// Mengirimkan ulang email verifikasi ke pengguna yang sedang masuk.
  Future<void> sendEmailVerification() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.sendEmailVerification();
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}
