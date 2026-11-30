import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/config/backend_mode_provider.dart';
import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/user_model.dart';
import '../data/demo_auth_repository.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';

part 'auth_provider.g.dart';

@riverpod
AuthRepository authRepository(AuthRepositoryRef ref) {
  final isDemo = ref.watch(isDemoModeProvider);
  return isDemo ? DemoAuthRepository() : FirebaseAuthRepository();
}

@riverpod
Stream<UserModel?> authState(AuthStateRef ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository.authStateChanges;
}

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

@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  AuthNotifierState build() => const AuthNotifierState();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> signInWithEmail(String email, String password) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.signInWithEmail(email, password);
      state = state.copyWith(isLoading: false, user: user);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
    }
  }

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
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
      rethrow;
    }
  }

  Future<void> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repository.signInWithGoogle();
      state = state.copyWith(isLoading: false, user: user);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.signOut();
      state = const AuthNotifierState();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
      rethrow;
    }
  }

  Future<void> sendEmailVerification() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repository.sendEmailVerification();
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppException.extractMessage(e),
      );
      rethrow;
    }
  }
}
