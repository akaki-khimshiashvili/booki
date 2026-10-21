// lib/features/auth/presentation/widgets/auth_prompt.dart
import 'package:flutter/material.dart';

import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../screens/complete_profile_screen.dart';
import '../screens/login_screen.dart';

/// What a guest was trying to do when they hit something that needs an
/// account — so the prompt can say exactly what signing in unlocks
/// instead of a generic "please log in".
enum AuthPromptReason {
  /// The standing welcome banner on Home.
  home,
  book,
  aiChat,
  favorite,
  review,
  interests,
  bookingsTab,
  favoritesTab,
  account,
}

extension on AuthPromptReason {
  IconData get icon => switch (this) {
    AuthPromptReason.home => Icons.waving_hand_rounded,
    AuthPromptReason.book => Icons.event_seat_rounded,
    AuthPromptReason.aiChat => Icons.auto_awesome_rounded,
    AuthPromptReason.favorite => Icons.favorite_rounded,
    AuthPromptReason.review => Icons.rate_review_rounded,
    AuthPromptReason.interests => Icons.restaurant_menu_rounded,
    AuthPromptReason.bookingsTab => Icons.calendar_month_rounded,
    AuthPromptReason.favoritesTab => Icons.favorite_rounded,
    AuthPromptReason.account => Icons.person_rounded,
  };

  String title(AppLocalizations l10n) => switch (this) {
    AuthPromptReason.home => l10n.homeGuestTitle,
    AuthPromptReason.book => l10n.authPromptBookTitle,
    AuthPromptReason.aiChat => l10n.authPromptAiTitle,
    AuthPromptReason.favorite => l10n.authPromptFavoriteTitle,
    AuthPromptReason.review => l10n.authPromptReviewTitle,
    AuthPromptReason.interests => l10n.authPromptInterestsTitle,
    AuthPromptReason.bookingsTab => l10n.authPromptBookingsTitle,
    AuthPromptReason.favoritesTab => l10n.authPromptFavoritesTabTitle,
    AuthPromptReason.account => l10n.authPromptAccountTitle,
  };

  String body(AppLocalizations l10n) => switch (this) {
    AuthPromptReason.home => l10n.homeGuestBody,
    AuthPromptReason.book => l10n.authPromptBookBody,
    AuthPromptReason.aiChat => l10n.authPromptAiBody,
    AuthPromptReason.favorite => l10n.authPromptFavoriteBody,
    AuthPromptReason.review => l10n.authPromptReviewBody,
    AuthPromptReason.interests => l10n.authPromptInterestsBody,
    AuthPromptReason.bookingsTab => l10n.authPromptBookingsBody,
    AuthPromptReason.favoritesTab => l10n.authPromptFavoritesTabBody,
    AuthPromptReason.account => l10n.authPromptAccountBody,
  };
}

bool get _isSignedIn => SupabaseConfig.client.auth.currentUser != null;

/// Guards an action that needs an account. Signed in: returns true right
/// away and the action just runs. Guest: shows the sign-in sheet for
/// [reason]; if they sign in from it, returns true so the caller carries
/// straight on with what they tapped (no second tap needed). Returns false
/// if they back out.
Future<bool> requireSignIn(
  BuildContext context, {
  required AuthPromptReason reason,
}) async {
  if (_isSignedIn) return true;
  HapticsService.tap();
  final signUp = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    // Dim to focus: this is a short modal decision, not a side panel
    // (apple-design §12).
    barrierColor: Colors.black.withValues(alpha: 0.4),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _AuthPromptSheet(reason: reason),
  );
  if (signUp == null || !context.mounted) return false;
  return openAuthScreen(context, signUp: signUp);
}

/// Opens log-in (or sign-up) on top of whatever the guest was doing. It
/// closes itself once they're signed in. Returns whether they are now —
/// with a mobile number on file, so whatever they tapped (booking above
/// all) never carries on for an account that still needs one (a first
/// Google sign-in).
Future<bool> openAuthScreen(
  BuildContext context, {
  required bool signUp,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  await navigator.push(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => LoginScreen(initialSignUp: signUp),
    ),
  );
  if (!_isSignedIn) return false;
  if (!navigator.mounted) return true;
  return ensurePhoneOnFile(navigator.context);
}

/// The sheet: what signing in unlocks for the thing they just tapped, then
/// the choices in order of weight — create an account (the common path
/// for a guest), log in, or not now. Slides up from the bottom and is
/// dismissed back down, by drag or tap outside (apple-design §7).
class _AuthPromptSheet extends StatelessWidget {
  final AuthPromptReason reason;

  const _AuthPromptSheet({required this.reason});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 24),
            _ReasonBadge(icon: reason.icon, size: 64),
            const SizedBox(height: 18),
            Text(
              reason.title(l10n),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              reason.body(l10n),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),
            _AuthButtons(
              onSignUp: () => Navigator.of(context).pop(true),
              onLogIn: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: colorScheme.onSurfaceVariant,
                minimumSize: const Size.fromHeight(44),
              ),
              child: Text(l10n.authPromptNotNow),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sign-in prompt placed in the page itself, for screens that are nothing
/// but personal data (Bookings, Favorites) and for the account area of
/// Settings — the same message and buttons as the sheet, without a sheet.
/// [compact] lays it out as a card rather than a centered empty state.
class GuestAuthPrompt extends StatelessWidget {
  final AuthPromptReason reason;
  final bool compact;

  const GuestAuthPrompt({
    super.key,
    required this.reason,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    void open({required bool signUp}) {
      HapticsService.tap();
      openAuthScreen(context, signUp: signUp);
    }

    final buttons = _AuthButtons(
      onSignUp: () => open(signUp: true),
      onLogIn: () => open(signUp: false),
      sideBySide: compact,
    );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ReasonBadge(icon: reason.icon, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reason.title(l10n),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reason.body(l10n),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            buttons,
          ],
        ),
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ReasonBadge(icon: reason.icon, size: 72),
              const SizedBox(height: 20),
              Text(
                reason.title(l10n),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                reason.body(l10n),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 28),
              buttons,
            ],
          ),
        ),
      ),
    );
  }
}

/// A soft accent disc holding the feature's glyph.
class _ReasonBadge extends StatelessWidget {
  final IconData icon;
  final double size;

  const _ReasonBadge({required this.icon, required this.size});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: primary, size: size * 0.44),
    );
  }
}

/// "Create account" (filled — the common path for a guest) and "Log in"
/// (tinted — equally reachable, lighter weight). Both dip on touch-down
/// and tick a haptic with it (apple-design §1, §13).
class _AuthButtons extends StatelessWidget {
  final VoidCallback onSignUp;
  final VoidCallback onLogIn;
  final bool sideBySide;

  const _AuthButtons({
    required this.onSignUp,
    required this.onLogIn,
    this.sideBySide = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final height = sideBySide ? 44.0 : 52.0;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(height / 2),
    );
    const textStyle = TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600);

    final signUp = Listener(
      onPointerDown: (_) => HapticsService.tap(),
      child: PressFeedback(
        scale: 0.97,
        child: FilledButton(
          onPressed: onSignUp,
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(height),
            shape: shape,
            textStyle: textStyle,
          ),
          child: _OneLineLabel(l10n.authPromptCreateAccount),
        ),
      ),
    );
    final logIn = Listener(
      onPointerDown: (_) => HapticsService.tap(),
      child: PressFeedback(
        scale: 0.97,
        child: FilledButton(
          onPressed: onLogIn,
          style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(height),
            shape: shape,
            textStyle: textStyle,
            backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
            foregroundColor: colorScheme.primary,
            elevation: 0,
          ),
          child: _OneLineLabel(l10n.logIn),
        ),
      ),
    );

    if (sideBySide) {
      return Row(
        children: [
          Expanded(child: signUp),
          const SizedBox(width: 10),
          Expanded(child: logIn),
        ],
      );
    }
    return Column(children: [signUp, const SizedBox(height: 10), logIn]);
  }
}

/// A button label kept on one centered line. Side by side, each button
/// gets half the width, and "ანგარიშის შექმნა" would otherwise wrap onto
/// two left-aligned lines; this shrinks it just enough to fit instead.
class _OneLineLabel extends StatelessWidget {
  final String text;

  const _OneLineLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, textAlign: TextAlign.center),
    );
  }
}
