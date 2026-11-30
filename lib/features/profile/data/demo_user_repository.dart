import 'package:image_picker/image_picker.dart';

import '../../../core/exceptions/app_exception.dart';
import '../../../core/utils/image_data_uri_helper.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/services/local_demo_store.dart';
import '../domain/user_repository.dart';

/// Implementasi [UserRepository] berbasis [LocalDemoStore] untuk Mode Demo Gratis.
class DemoUserRepository implements UserRepository {
  final LocalDemoStore _store;

  DemoUserRepository({LocalDemoStore? store})
      : _store = store ?? LocalDemoStore.instance;

  @override
  Future<UserModel> getUserById(String userId) async {
    final user = _store.getUserById(userId);
    if (user == null) {
      throw const ServerException('Pengguna tidak ditemukan.');
    }
    return user;
  }

  @override
  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    String? photoUrl,
    UserRole? role,
  }) async {
    final existing = _store.getUserById(userId);
    if (existing == null) {
      throw const ServerException('Pengguna tidak ditemukan.');
    }
    final updated = existing.copyWith(
      name: name ?? existing.name,
      phone: phone ?? existing.phone,
      photoUrl: photoUrl ?? existing.photoUrl,
      role: role ?? existing.role,
      updatedAt: DateTime.now(),
    );
    _store.upsertUser(updated);
  }

  @override
  Future<String> uploadProfilePhoto(String userId, XFile photo) async {
    final dataUri = await ImageDataUriHelper.xFileToDataUri(photo);
    await updateProfile(userId, photoUrl: dataUri);
    return dataUri;
  }
}
