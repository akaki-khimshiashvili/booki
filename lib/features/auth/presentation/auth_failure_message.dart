// lib/features/auth/presentation/auth_failure_message.dart
import '../../../core/error/failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/auth_repository.dart';

/// What to tell the diner about a failed auth request: our own codes and
/// Supabase's common ones in their language, anything rarer as Supabase
/// phrased it.
String authFailureMessage(AppLocalizations l10n, Object error) {
  if (error is! AppFailure) return l10n.genericErrorTryAgain;
  return switch (error.code) {
    AuthFailureCodes.accountUsesGoogle => l10n.authErrorAccountUsesGoogle,
    AuthFailureCodes.accountUsesOtherProvider =>
      l10n.authErrorAccountUsesOtherProvider,
    AuthFailureCodes.accountExists => l10n.authErrorAccountExists,
    AuthFailureCodes.googleNotConfigured => l10n.authErrorGoogleNotConfigured,
    AuthFailureCodes.googleFailed => l10n.authErrorGoogleFailed,
    AuthFailureCodes.googleCancelled => l10n.authErrorGoogleCancelled,
    AuthFailureCodes.offline => l10n.authErrorOffline,
    'invalid_credentials' => l10n.authErrorInvalidCredentials,
    'email_not_confirmed' => l10n.authErrorEmailNotConfirmed,
    'weak_password' => l10n.authErrorWeakPassword,
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' => l10n.authErrorRateLimited,
    'otp_expired' => l10n.authErrorCodeExpired,
    'same_password' => l10n.authErrorSamePassword,
    _ => error.message,
  };
}
