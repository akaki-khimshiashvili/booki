// lib/features/auth/presentation/auth_failure_message.dart
import '../../../core/error/failure.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/auth_repository.dart';

/// What to tell the diner about a failed auth request: our own codes in
/// their language, anything else as Supabase phrased it.
String authFailureMessage(AppLocalizations l10n, Object error) {
  if (error is! AppFailure) return 'Something went wrong';
  return switch (error.code) {
    AuthFailureCodes.accountUsesGoogle => l10n.authErrorAccountUsesGoogle,
    AuthFailureCodes.accountUsesOtherProvider =>
      l10n.authErrorAccountUsesOtherProvider,
    AuthFailureCodes.accountExists => l10n.authErrorAccountExists,
    AuthFailureCodes.googleNotConfigured => l10n.authErrorGoogleNotConfigured,
    AuthFailureCodes.googleFailed => l10n.authErrorGoogleFailed,
    _ => error.message,
  };
}
