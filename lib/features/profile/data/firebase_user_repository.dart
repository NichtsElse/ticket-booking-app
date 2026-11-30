import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/utils/image_data_uri_helper.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../domain/user_repository.dart';

/// Implementasi [UserRepository] menggunakan Cloud Firestore (Spark Free Tier).
/// Foto profil disimpan sebagai Data URI Base64 terkompresi sehingga tidak
/// memerlukan Firebase Storage Blaze Plan.
class FirebaseUserRepository implements UserRepository {
  final FirebaseFirestore _firestore;

  FirebaseUserRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<UserModel> getUserById(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) {
        throw const ServerException('Pengguna tidak ditemukan.');
      }
      return UserModel.fromFirestore(doc);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal mengambil data pengguna.');
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException(
        'Terjadi kesalahan saat mengambil data pengguna.',
      );
    }
  }

  @override
  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    String? photoUrl,
    UserRole? role,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      };
      if (name != null) updates['name'] = name;
      if (phone != null) updates['phone'] = phone;
      if (photoUrl != null) updates['photoUrl'] = photoUrl;
      if (role != null) updates['role'] = role.value;

      if (updates.length <= 1) return;
      await _firestore.collection('users').doc(userId).update(updates);
    } on FirebaseException catch (e) {
      throw ServerException(e.message ?? 'Gagal memperbarui profil.');
    } catch (e) {
      if (e is AppException) rethrow;
      throw const ServerException('Terjadi kesalahan saat memperbarui profil.');
    }
  }

  @override
  Future<String> uploadProfilePhoto(String userId, XFile photo) async {
    try {
      final dataUri = await ImageDataUriHelper.xFileToDataUri(photo);
      await updateProfile(userId, photoUrl: dataUri);
      return dataUri;
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException('Terjadi kesalahan saat mengunggah foto profil.');
    }
  }
}
