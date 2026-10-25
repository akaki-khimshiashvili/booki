// lib/features/auth/data/auth_repository.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/cache/disk_cache.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/error/failure.dart';

/// [AppFailure.code]s the auth screens turn into their own (localized)
/// messages rather than showing [AppFailure.message].
abstract final class AuthFailureCodes {
  /// The diner closed Google's account picker — not an error to show.
  static const googleCancelled = 'google_cancelled';

  /// GOOGLE_WEB_CLIENT_ID / the native client setup is missing or wrong.
  static const googleNotConfigured = 'google_not_configured';
  static const googleFailed = 'google_failed';

  /// The email belongs to an account created with Google.
  static const accountUsesGoogle = 'account_uses_google';

  /// The email belongs to an account created some other way (Facebook).
  static const accountUsesOtherProvider = 'account_uses_other_provider';

  /// Sign-up with an email that already has a password account.
  static const accountExists = 'account_exists';

  /// The request never reached the server (no network).
  static const offline = 'offline';
}

class AuthRepository {
  /// The app's own link (scheme registered in AndroidManifest.xml and
  /// Info.plist). supabase_flutter picks it up and signs the diner in.
  static const appCallbackUrl = 'booki://login-callback';

  /// Where the confirmation email's link lands after Supabase verifies it:
  /// the email-confirmed web page (hosting/index.html), which works on any
  /// device and hands off to [appCallbackUrl] on phones. Without that page
  /// deployed (EMAIL_CONFIRMED_URL unset), straight to the app. Either URL
  /// must be listed under Auth → URL Configuration → Redirect URLs in the
  /// Supabase dashboard, or Supabase falls back to the Site URL.
  static String get emailRedirectUrl {
    final page = dotenv.env['EMAIL_CONFIRMED_URL']?.trim();
    return page == null || page.isEmpty ? appCallbackUrl : page;
  }

  final SupabaseClient _client = SupabaseConfig.client;

  /// Native Google sign-in exists on Android and iOS only; elsewhere the
  /// button isn't offered.
  static bool get isGoogleSignInSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// google_sign_in must be initialized exactly once per app run; every
  /// Google sign-in awaits this same future.
  static Future<void>? _googleInit;

  /// The unhashed nonce for this app run. Google bakes its SHA-256 into
  /// every ID token it issues (passed at initialize); Supabase re-hashes
  /// this raw value and compares, so an ID token lifted from somewhere
  /// else can't be replayed into this app.
  static final String _rawNonce = _generateNonce();

  static String _generateNonce() {
    final random = Random.secure();
    return base64Url.encode(List<int>.generate(32, (_) => random.nextInt(256)));
  }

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
        code: AuthFailureCodes.offline,
      );
    }
    return AppFailure(e.message, code: e.code);
  }

  /// The sign-in methods the confirmed account behind [email] uses —
  /// 'email' (has a password), 'google', … — or empty when there's none.
  /// See auth_providers_for_email in the database.
  ///
  /// Fails open (empty) if the lookup itself fails: it only decides which
  /// message to show or whether to steer someone to their original
  /// method, never whether a sign-in is allowed — Supabase still does all
  /// the actual credential checking.
  Future<Set<String>> _providersForEmail(String email) async {
    try {
      final result = await _client.rpc(
        'auth_providers_for_email',
        params: {'p_email': email.trim()},
      );
      return {for (final p in (result as List? ?? const [])) p.toString()};
    } catch (e) {
      debugPrint('auth_providers_for_email failed: $e');
      return const {};
    }
  }

  /// For an email/password attempt: the failure telling someone their
  /// account has no password and which method it uses instead, or null if
  /// [providers] doesn't rule a password out.
  ///
  /// Only this direction is ever turned away. Google sign-in on an email
  /// that already has an account — a diner's, or one made for the partner
  /// app — signs into that same account: Google has verified the address,
  /// so Supabase links the Google identity to the existing user (same id,
  /// bookings, role; the password keeps working too).
  AppFailure? _passwordlessAccountFailure(Set<String> providers) {
    if (providers.isEmpty || providers.contains('email')) return null;
    if (providers.contains('google')) {
      return const AppFailure(
        'This email is registered with Google. Continue with Google instead.',
        code: AuthFailureCodes.accountUsesGoogle,
      );
    }
    return const AppFailure(
      'This email is registered with a different sign-in method.',
      code: AuthFailureCodes.accountUsesOtherProvider,
    );
  }

  /// [firstName], [lastName] and [phone] ride along as sign-up metadata;
  /// the database's new-user trigger (handle_new_user) copies them into the
  /// profile. They can't be written from here directly: with email
  /// confirmation on, there's no session yet to pass the profiles
  /// row-level security.
  ///
  /// An email that already has an account is turned away up front with
  /// the method to use instead — Supabase on its own either errors
  /// generically or (with confirmations on) pretends to succeed.
  Future<void> signUp({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    final providers = await _providersForEmail(email);
    if (providers.contains('email')) {
      throw const AppFailure(
        'An account with this email already exists. Log in instead.',
        code: AuthFailureCodes.accountExists,
      );
    }
    final wrongMethod = _passwordlessAccountFailure(providers);
    if (wrongMethod != null) throw wrongMethod;

    try {
      await _client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: emailRedirectUrl,
        data: {'first_name': firstName, 'last_name': lastName, 'phone': phone},
      );
    } on AuthException catch (e) {
      if (e.code == 'user_already_exists' || e.code == 'email_exists') {
        throw const AppFailure(
          'An account with this email already exists. Log in instead.',
          code: AuthFailureCodes.accountExists,
        );
      }
      throw _mapAuthException(e);
    }
  }

  /// A wrong password on an account that was made with Google gets told
  /// to use Google, rather than a misleading "invalid credentials". The
  /// lookup only happens after Supabase has already rejected the attempt.
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      if (e.code == 'invalid_credentials') {
        final wrongMethod = _passwordlessAccountFailure(
          await _providersForEmail(email),
        );
        if (wrongMethod != null) throw wrongMethod;
      }
      throw _mapAuthException(e);
    }
  }

  Future<void> _initializeGoogle() {
    return _googleInit ??=
        () async {
          final serverClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
          if (serverClientId == null || serverClientId.isEmpty) {
            throw const AppFailure(
              'Google sign-in is not configured (GOOGLE_WEB_CLIENT_ID is missing from .env).',
              code: AuthFailureCodes.googleNotConfigured,
            );
          }
          // iOS reads its own client ID (GIDClientID) from Info.plist — see
          // ios/Flutter/GoogleSignIn.xcconfig.example.
          await GoogleSignIn.instance.initialize(
            serverClientId: serverClientId,
            nonce: sha256.convert(utf8.encode(_rawNonce)).toString(),
          );
        }().catchError((Object e, StackTrace st) {
          // A failed setup can be retried on the next tap.
          _googleInit = null;
          Error.throwWithStackTrace(e, st);
        });
  }

  /// Native Google sign-in: the system account picker (Credential Manager
  /// on Android, the Google SDK sheet on iOS) hands back a Google ID
  /// token, which Supabase verifies and exchanges for a session. A first
  /// Google sign-in creates the account (handle_new_user fills in the
  /// name; the phone is asked for right after — see ensurePhoneOnFile).
  ///
  /// An email that already has an account (email/password, including
  /// partner-app accounts) signs into that account — Supabase links the
  /// Google identity to it, since Google has verified the email.
  ///
  /// Needs, besides GOOGLE_WEB_CLIENT_ID: the Google provider enabled in
  /// Supabase with the web + iOS client IDs, an Android OAuth client per
  /// signing key's SHA-1 (debug and release), and the iOS client in
  /// Info.plist. See SETUP_WINDOWS_ANDROID.md / SETUP_MAC_IOS.md.
  Future<void> signInWithGoogle() async {
    await _initializeGoogle();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      throw _mapGoogleException(e);
    }

    try {
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AppFailure(
          'Google did not return an ID token.',
          code: AuthFailureCodes.googleFailed,
        );
      }

      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        nonce: _rawNonce,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    } finally {
      // The Google session was only needed for the ID token; dropping it
      // means the next tap shows the account picker again (so switching
      // accounts works) and nothing Google-side outlives a Booki log-out.
      unawaited(GoogleSignIn.instance.signOut().catchError((_) {}));
    }
  }

  AppFailure _mapGoogleException(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
      case GoogleSignInExceptionCode.interrupted:
        // On Android a misconfigured client (wrong SHA-1 / package name /
        // serverClientId) also surfaces as "canceled" — say so while
        // developing, since there's nothing else to go on.
        if (kDebugMode) {
          debugPrint(
            'Google sign-in canceled (${e.description}). If you did not '
            'cancel it yourself, check that this build\'s signing SHA-1 and '
            'package name are registered as an Android OAuth client and '
            'that GOOGLE_WEB_CLIENT_ID is the *web* client ID.',
          );
        }
        return const AppFailure(
          'Google sign-in was canceled.',
          code: AuthFailureCodes.googleCancelled,
        );
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        debugPrint('Google sign-in misconfigured: ${e.description}');
        return const AppFailure(
          'Google sign-in is not configured correctly.',
          code: AuthFailureCodes.googleNotConfigured,
        );
      default:
        debugPrint('Google sign-in failed: ${e.code} ${e.description}');
        return const AppFailure(
          'Google sign-in failed. Please try again.',
          code: AuthFailureCodes.googleFailed,
        );
    }
  }

  /// Launches the Facebook OAuth flow. Same provider/redirect setup caveat
  /// as [signInWithGoogle].
  Future<void> signInWithFacebook() async {
    try {
      // Without redirectTo the flow ends on the project's Site URL
      // instead of coming back into the app.
      await _client.auth.signInWithOAuth(
        OAuthProvider.facebook,
        redirectTo: appCallbackUrl,
      );
    } on AuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> signOut() async {
    // Personal data saved on the device (profile, chats) goes with the
    // session — cleared first, so it's gone even if the server call fails.
    // Same for booking reminders still waiting to fire.
    await DiskCache.clearUserData();
    await NotificationService.cancelAllBookingReminders();
    await _client.auth.signOut();
  }

  /// A Google account has no password to reset — point it at Google
  /// instead of mailing a code.
  Future<void> requestPasswordReset({required String email}) async {
    final wrongMethod = _passwordlessAccountFailure(
      await _providersForEmail(email),
    );
    if (wrongMethod != null) throw wrongMethod;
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
    // The account is gone; nothing of it may stay on the device. Local
    // sign-out only -- the server session went with the user.
    await DiskCache.clearUserData();
    await NotificationService.cancelAllBookingReminders();
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }
}
