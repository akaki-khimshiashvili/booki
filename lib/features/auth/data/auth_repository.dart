// lib/features/auth/data/auth_repository.dart
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';

class AuthRepository {
  final SupabaseClient _client = SupabaseConfig.client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  /// Maps a GoTrue [AuthException] to an [AppFailure] with a message safe to
  /// show a user. [AuthRetryableFetchException] in particular carries the
  /// raw underlying exception's `toString()` as its message (e.g. a
  /// `ClientException`/`SocketException` when there's no network) — never
  /// something to put in front of a user, so it gets a friendly message here
  /// instead.
  AppFailure _mapAuthException(AuthException e) {
    if (e is AuthRetryableFetchException) {
      return const AppFailure(
        'No internet connection. Please check your connection and try again.',
      );
    }
    return AppFailure(e.message, code: e.code);
  }

  /// [firstName], [lastName] and [phone] ride along as sign-up metadata;
  /// the database's new-user trigger (handle_new_user) copies them into the
  /// profile. They can't be written from here directly: with email
  /// confirmation on, there's no session yet to pass the profiles
  /// row-level security.
  Future<void> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    try {
      await _client.auth.signUp(
        email: email,
        password: password,
        data: {'first_name': firstName, 'last_name': lastName, 'phone': phone},
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Launches the Google OAuth flow. Requires the Google provider to be
  /// enabled (with its client ID/secret) in the Supabase dashboard, and the
  /// app's redirect URL scheme registered there and in the native platform
  /// projects — neither of which is set up yet on a fresh `com.example.booki`
  /// bundle id.
  Future<void> signInWithGoogle() async {
    try {
      await _client.auth.signInWithOAuth(OAuthProvider.google);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Launches the Facebook OAuth flow. Same provider/redirect setup caveat
  /// as [signInWithGoogle].
  Future<void> signInWithFacebook() async {
    try {
      await _client.auth.signInWithOAuth(OAuthProvider.facebook);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(email);
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> verifyPasswordResetCode({
    required String email,
    required String code,
  }) async {
    try {
      await _client.auth.verifyOTP(
        type: OtpType.recovery,
        email: email,
        token: code,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> updatePassword({required String newPassword}) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> deleteAccount() async {
    try {
      final response = await _client.functions.invoke('delete-account');
      if (response.status != 200) {
        throw AppFailure('Failed to delete account. Please try again.');
      }
    } catch (e) {
      throw AppFailure('Failed to delete account. Please try again.');
    }
  }
}
