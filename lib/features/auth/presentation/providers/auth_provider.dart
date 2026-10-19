// lib/features/auth/presentation/providers/auth_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/auth_repository.dart';
import '../../../../core/error/failure.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authStateProvider = StreamProvider((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

/// The signed-in user's id, or null for a guest. The app can be browsed
/// without an account, so anything loaded per user (favorites, bookings,
/// profile, chats, "my review") watches this: it reloads the moment
/// someone logs in or out, instead of keeping the last user's data — or a
/// guest's empty state — around. Token refreshes don't change the id, so
/// they don't cause reloads.
final currentUserIdProvider = Provider<String?>((ref) {
  final fromStream = ref.watch(authStateProvider).valueOrNull;
  if (fromStream != null) return fromStream.session?.user.id;
  return ref.watch(authRepositoryProvider).currentUser?.id;
});

/// Whether someone is signed in (vs. browsing as a guest).
final isSignedInProvider = Provider<bool>(
  (ref) => ref.watch(currentUserIdProvider) != null,
);

/// Tracks the state of an in-flight sign-in / sign-up request
final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
      return AuthController(ref.watch(authRepositoryProvider));
    });

class AuthController extends StateNotifier<AsyncValue<void>> {
  AuthController(this._repository) : super(const AsyncData(null));

  final AuthRepository _repository;

  Future<bool> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    try {
      await _repository.signIn(email: email, password: password);
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    state = const AsyncLoading();
    try {
      await _repository.signUp(
        email: email,
        password: password,
        firstName: firstName,
        lastName: lastName,
        phone: phone,
      );
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  /// Closing Google's account picker just returns to the form — no error.
  Future<bool> signInWithGoogle() async {
    state = const AsyncLoading();
    try {
      await _repository.signInWithGoogle();
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = e.code == AuthFailureCodes.googleCancelled
          ? const AsyncData(null)
          : AsyncError(e, st);
      return false;
    }
  }

  Future<bool> signInWithFacebook() async {
    state = const AsyncLoading();
    try {
      await _repository.signInWithFacebook();
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

/// Tracks the state of an in-flight password reset request (request code /
/// verify code / set new password all share this — only one step is ever
/// in flight at a time).
final passwordResetProvider =
    StateNotifierProvider<PasswordResetController, AsyncValue<void>>((ref) {
      return PasswordResetController(ref.watch(authRepositoryProvider));
    });

class PasswordResetController extends StateNotifier<AsyncValue<void>> {
  PasswordResetController(this._repository) : super(const AsyncData(null));

  final AuthRepository _repository;

  Future<bool> requestCode({required String email}) async {
    state = const AsyncLoading();
    try {
      await _repository.requestPasswordReset(email: email);
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }

  /// Verifies the emailed code and sets the new password as one atomic
  /// step, so the UI sees a single loading transition rather than a flicker
  /// between the two underlying calls.
  Future<bool> verifyCodeAndSetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    state = const AsyncLoading();
    try {
      await _repository.verifyPasswordResetCode(email: email, code: code);
      await _repository.updatePassword(newPassword: newPassword);
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

/// Tracks the state of an in-flight account deletion request
final accountDeletionProvider =
    StateNotifierProvider<AccountDeletionController, AsyncValue<void>>((ref) {
      return AccountDeletionController(ref.watch(authRepositoryProvider));
    });

class AccountDeletionController extends StateNotifier<AsyncValue<void>> {
  AccountDeletionController(this._repository) : super(const AsyncData(null));

  final AuthRepository _repository;

  Future<bool> deleteAccount() async {
    state = const AsyncLoading();
    try {
      await _repository.deleteAccount();
      state = const AsyncData(null);
      return true;
    } on AppFailure catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}
