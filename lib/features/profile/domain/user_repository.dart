import 'package:image_picker/image_picker.dart';

import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';

/// Interface abstrak untuk operasi data profil pengguna.
abstract class UserRepository {
  Future<UserModel> getUserById(String userId);

  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    String? photoUrl,
    UserRole? role,
  });

  /// Memvalidasi dan mengonversi foto [XFile] ke Data URI Base64 (100% gratis
  /// tanpa memerlukan layanan storage berbayar) serta menyimpannya ke profil.
  Future<String> uploadProfilePhoto(String userId, XFile photo);
}
