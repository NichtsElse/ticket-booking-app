import '../../../shared/models/user_model.dart';

/// Interface abstrak untuk operasi autentikasi.
///
/// Implementasi konkret: [FirebaseAuthRepository]
abstract class AuthRepository {
  /// Mendaftarkan pengguna baru dengan email dan kata sandi.
  ///
  /// Mengirimkan email verifikasi setelah registrasi berhasil.
  /// Throws [EmailAlreadyInUseException] jika email sudah terdaftar.
  /// Throws [WeakPasswordException] jika kata sandi terlalu lemah.
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  );

  /// Masuk menggunakan email dan kata sandi.
  ///
  /// Throws [InvalidCredentialsException] jika email/kata sandi salah.
  /// Throws [EmailNotVerifiedException] jika email belum diverifikasi.
  /// Throws [AccountLockedException] jika akun dikunci sementara.
  Future<UserModel> signInWithEmail(String email, String password);

  /// Masuk menggunakan akun Google.
  ///
  /// Membuat akun baru di Firestore jika pengguna belum terdaftar.
  Future<UserModel> signInWithGoogle();

  /// Mengirimkan tautan reset kata sandi ke alamat email.
  Future<void> sendPasswordResetEmail(String email);

  /// Mengirimkan ulang email verifikasi ke pengguna yang sedang masuk.
  Future<void> sendEmailVerification();

  /// Keluar dari akun dan menghapus sesi lokal.
  Future<void> signOut();

  /// Stream perubahan status autentikasi.
  ///
  /// Mengembalikan [UserModel] jika pengguna masuk, atau `null` jika keluar.
  Stream<UserModel?> get authStateChanges;
}
