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

  Future<bool> signUp({required String email, required String password}) async {
    state = const AsyncLoading();
    try {
      await _repository.signUp(email: email, password: password);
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
