import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/user_model.dart';
import '../domain/user_repository.dart';

/// Implementasi [UserRepository] menggunakan Firestore dan Firebase Storage.
///
/// Koleksi Firestore: `users/{userId}`
/// Storage path: `profile_photos/{userId}`
class FirebaseUserRepository implements UserRepository {
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  /// Ukuran maksimal foto profil: 2MB
  static const int _maxPhotoSizeBytes = 2 * 1024 * 1024;

  /// Format foto yang diizinkan
  static const List<String> _allowedExtensions = ['jpg', 'jpeg', 'png'];

  FirebaseUserRepository({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  @override
  Future<UserModel> getUserById(String userId) async {
    try {
      final doc =
          await _firestore.collection('users').doc(userId).get();

      if (!doc.exists) {
        throw const ServerException('Pengguna tidak ditemukan.');
      }

      return UserModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal mengambil data pengguna.');
    } on AppException {
      rethrow;
    } catch (e) {
      throw ServerException(
          'Terjadi kesalahan saat mengambil data pengguna.');
    }
  }

  @override
  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    String? photoUrl,
  }) async {
    try {
      final Map<String, dynamic> updates = {
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };

      if (name != null) updates['name'] = name;
      if (phone != null) updates['phone'] = phone;
      if (photoUrl != null) updates['photoUrl'] = photoUrl;

      if (updates.length <= 1) {
        // Tidak ada field yang diperbarui selain updatedAt
        return;
      }

      await _firestore.collection('users').doc(userId).update(updates);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal memperbarui profil.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException('Terjadi kesalahan saat memperbarui profil.');
    }
  }

  @override
  Future<String> uploadProfilePhoto(String userId, File photo) async {
    // Validasi ukuran file
    final fileSize = await photo.length();
    if (fileSize > _maxPhotoSizeBytes) {
      throw const InvalidPhotoSizeException();
    }

    // Validasi format file
    final filePath = photo.path;
    final dotIndex = filePath.lastIndexOf('.');
    final extension = dotIndex != -1
        ? filePath.substring(dotIndex + 1).toLowerCase()
        : '';
    if (!_allowedExtensions.contains(extension)) {
      throw const InvalidPhotoFormatException();
    }

    try {
      final storageRef = _storage
          .ref()
          .child('profile_photos')
          .child('$userId.$extension');

      final uploadTask = await storageRef.putFile(
        photo,
        SettableMetadata(contentType: 'image/$extension'),
      );

      final downloadUrl = await uploadTask.ref.getDownloadURL();
      return downloadUrl;
    } on FirebaseException catch (e) {
      throw ServerException(
          e.message ?? 'Gagal mengunggah foto profil.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
          'Terjadi kesalahan saat mengunggah foto profil.');
    }
  }
}
