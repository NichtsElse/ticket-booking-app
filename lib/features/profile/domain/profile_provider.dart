import 'package:image_picker/image_picker.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../data/demo_user_repository.dart';
import '../data/firebase_user_repository.dart';
import '../domain/user_repository.dart';

part 'profile_provider.g.dart';

@riverpod
UserRepository userRepository(UserRepositoryRef ref) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo ? DemoUserRepository() : FirebaseUserRepository();
}

@riverpod
Future<UserModel> userProfile(UserProfileRef ref, String userId) async {
  final repository = ref.watch(userRepositoryProvider);
  return repository.getUserById(userId);
}

class ProfileNotifierState {
  const ProfileNotifierState({
    this.isLoading = false,
    this.isUploadingPhoto = false,
    this.error,
    this.user,
  });

  final bool isLoading;
  final bool isUploadingPhoto;
  final String? error;
  final UserModel? user;

  ProfileNotifierState copyWith({
    bool? isLoading,
    bool? isUploadingPhoto,
    String? error,
    UserModel? user,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return ProfileNotifierState(
      isLoading: isLoading ?? this.isLoading,
      isUploadingPhoto: isUploadingPhoto ?? this.isUploadingPhoto,
      error: clearError ? null : (error ?? this.error),
      user: clearUser ? null : (user ?? this.user),
    );
  }
}

@riverpod
class ProfileNotifier extends _$ProfileNotifier {
  @override
  ProfileNotifierState build() => const ProfileNotifierState();

  UserRepository get _repository => ref.read(userRepositoryProvider);

  Future<void> updateProfile(
    String userId, {
    String? name,
    String? phone,
    UserRole? role,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.updateProfile(
        userId,
        name: name,
        phone: phone,
        role: role,
      );
      ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
      rethrow;
    }
  }

  Future<void> uploadProfilePhoto(String userId, XFile photo) async {
    state = state.copyWith(isUploadingPhoto: true, clearError: true);
    try {
      await _repository.uploadProfilePhoto(userId, photo);
      ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(isUploadingPhoto: false);
    } catch (e) {
      state = state.copyWith(
        isUploadingPhoto: false,
        error: AppException.extractMessage(e),
      );
      rethrow;
    }
  }
}
