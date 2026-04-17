import 'dart:io';

import '../../../shared/models/user_model.dart';

/// Interface abstrak untuk operasi data profil pengguna.
///
/// Implementasi konkret: [FirebaseUserRepository]
abstract class UserRepository {
  /// Mengambil data profil pengguna berdasarkan ID.
  ///
  /// Throws [ServerException] jika pengguna tidak ditemukan.
  Future<UserModel> getUserById(String userId);

  /// Memperbarui data profil pengguna (nama, nomor telepon, atau URL foto).
  ///
  /// Hanya field yang tidak null yang akan diperbarui.
  /// Throws [InvalidPhoneException] jika format nomor telepon tidak valid.
  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    String? photoUrl,
  });

  /// Mengunggah foto profil ke Firebase Storage dan mengembalikan URL download.
  ///
  /// [photo] — file foto yang akan diunggah (JPG atau PNG, maks 2MB).
  /// Throws [InvalidPhotoSizeException] jika ukuran file > 2MB.
  /// Throws [InvalidPhotoFormatException] jika format file bukan JPG/PNG.
  Future<String> uploadProfilePhoto(String userId, File photo);
}
