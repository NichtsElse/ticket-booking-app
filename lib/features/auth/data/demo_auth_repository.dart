import '../../../core/exceptions/app_exception.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/user_model.dart';
import '../../../shared/services/local_demo_store.dart';
import '../../../shared/services/ticket_cache_service.dart';
import '../domain/auth_repository.dart';

/// Implementasi [AuthRepository] berbasis [LocalDemoStore] untuk Mode Demo Gratis.
class DemoAuthRepository implements AuthRepository {
  final LocalDemoStore _store;
  final Map<String, int> _failedAttempts = {};
  final Map<String, DateTime> _lockedUntil = {};

  DemoAuthRepository({LocalDemoStore? store})
      : _store = store ?? LocalDemoStore.instance;

  @override
  Future<UserModel> registerWithEmail(
    String email,
    String password,
    String name,
    String phone,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalized = email.trim().toLowerCase();
    if (_store.findUserByEmail(normalized) != null) {
      throw const EmailAlreadyInUseException();
    }
    if (password.length < 8) {
      throw const WeakPasswordException();
    }

    final now = DateTime.now();
    final user = UserModel(
      id: 'demo-user-${_store.newId().substring(0, 8)}',
      name: name.trim(),
      email: normalized,
      phone: phone.trim(),
      role: UserRole.pengguna,
      createdAt: now,
      updatedAt: now,
      lastActiveAt: now,
    );
    _store.upsertUser(user, password: password);
    _store.setCurrentUser(user.id);
    return user;
  }

  @override
  Future<UserModel> signInWithEmail(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalized = email.trim().toLowerCase();

    final locked = _lockedUntil[normalized];
    if (locked != null && DateTime.now().isBefore(locked)) {
      throw const AccountLockedException();
    }

    final user = _store.findUserByEmail(normalized);
    final savedPassword =
        user != null ? _store.getPasswordForUser(user.id) : null;

    if (user == null || savedPassword != password) {
      final count = (_failedAttempts[normalized] ?? 0) + 1;
      _failedAttempts[normalized] = count;
      if (count >= 5) {
        _lockedUntil[normalized] =
            DateTime.now().add(const Duration(minutes: 15));
        throw const AccountLockedException();
      }
      throw const InvalidCredentialsException();
    }

    _failedAttempts.remove(normalized);
    _lockedUntil.remove(normalized);

    final updated = user.copyWith(
      lastActiveAt: DateTime.now(),
      updatedAt: DateTime.now(),
      failedLoginAttempts: 0,
      clearLockedUntil: true,
    );
    _store.upsertUser(updated);
    _store.setCurrentUser(updated.id);
    return updated;
  }

  @override
  Future<UserModel> signInWithGoogle() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final existing = _store.findUserByEmail('pengguna@demo.com');
    if (existing != null) {
      final updated = existing.copyWith(lastActiveAt: DateTime.now());
      _store.upsertUser(updated);
      _store.setCurrentUser(updated.id);
      return updated;
    }

    final now = DateTime.now();
    final fallback = UserModel(
      id: 'demo-google-user',
      name: 'Pengguna Google Demo',
      email: 'google.demo@tiketku.id',
      phone: '081234567899',
      role: UserRole.pengguna,
      createdAt: now,
      updatedAt: now,
      lastActiveAt: now,
    );
    _store.upsertUser(fallback);
    _store.setCurrentUser(fallback.id);
    return fallback;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (email.trim().isEmpty) {
      throw const InvalidEmailException();
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  }

  @override
  Future<void> signOut() async {
    await TicketCacheService().clearAll();
    _store.setCurrentUser(null);
  }

  @override
  Stream<UserModel?> get authStateChanges => _store.watchAuthState();
}
