// lib/features/auth/presentation/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth_failure_message.dart';
import '../providers/auth_provider.dart';
import '../../data/auth_repository.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/phone_number.dart';
import '../../../../core/widgets/language_switcher.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../onboarding/presentation/screens/onboarding_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  /// Lands the form in sign-up mode instead of the default log-in mode —
  /// set when onboarding's "Get started" hands off here, since that button
  /// explicitly means "create an account", not "I already have one".
  final bool initialSignUp;

  const LoginScreen({super.key, this.initialSignUp = false});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();

  late bool _isSignUp = widget.initialSignUp;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(authControllerProvider.notifier);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final success = _isSignUp
        ? await controller.signUp(
            email: email,
            password: password,
            firstName: _firstNameController.text.trim(),
            lastName: _lastNameController.text.trim(),
            // Validated just above, so this is never null here.
            phone: normalizePhoneNumber(_phoneController.text)!,
          )
        : await controller.signIn(email: email, password: password);

    if (!mounted) return;

    if (success && _isSignUp) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.confirmEmailMessage)));
    }
  }

  void _signInWithGoogle() {
    ref.read(authControllerProvider.notifier).signInWithGoogle();
  }

  /// Shows why a request failed and, when the account behind the email
  /// was made another way, moves the form toward that way.
  void _showAuthError(Object error) {
    final l10n = AppLocalizations.of(context)!;
    final code = error is AppFailure ? error.code : null;

    // Sign-up on an email that already has a password account: over to
    // log-in, email kept.
    if (code == AuthFailureCodes.accountExists && _isSignUp) {
      setState(() => _isSignUp = false);
    }

    final offerGoogle =
        code == AuthFailureCodes.accountUsesGoogle &&
        AuthRepository.isGoogleSignInSupported;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(authFailureMessage(l10n, error)),
          backgroundColor: Colors.red,
          duration: Duration(seconds: offerGoogle ? 8 : 4),
          action: offerGoogle
              ? SnackBarAction(
                  label: l10n.continueWithGoogle,
                  textColor: Colors.white,
                  onPressed: _signInWithGoogle,
                )
              : null,
        ),
      );
  }

  /// Onboarding only ever shows once per device (OnboardingGate in
  /// main.dart) — this is the one way back to it for anyone who's already
  /// past that, logged-out visitors included, so it lives right here on
  /// the screen onboarding hands off to, not buried anywhere else. A
  /// plain push, not a route swap: closing it (any of its three exits)
  /// just returns to this same screen, switching into sign-up mode first
  /// if that's the exit that was tapped.
  Future<void> _replayOnboarding() async {
    HapticsService.tap();
    final exit = await Navigator.of(context).push<OnboardingExit>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => OnboardingScreen(
          onFinished: (exit) => Navigator.of(context).pop(exit),
        ),
      ),
    );
    if (!mounted || exit == null || exit == OnboardingExit.skip) return;
    setState(() => _isSignUp = exit == OnboardingExit.signUp);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;
    final l10n = AppLocalizations.of(context)!;

    // Opened on top of the app (a guest tapped something that needs an
    // account): once they're signed in, step aside and hand them straight
    // back to what they were doing.
    // Removed rather than popped if something (the phone prompt) has
    // already been pushed above it, so that doesn't get closed instead.
    ref.listen(authStateProvider, (previous, next) {
      final signedIn = next.valueOrNull?.session != null;
      final navigator = Navigator.of(context);
      final route = ModalRoute.of(context);
      if (!signedIn || route == null || !navigator.canPop()) return;
      if (route.isCurrent) {
        navigator.pop(true);
      } else {
        navigator.removeRoute(route);
      }
    });

    ref.listen(authControllerProvider, (previous, next) {
      next.whenOrNull(error: (error, _) => _showAuthError(error));
    });

    return Scaffold(
      backgroundColor: colorScheme.surface,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        // Guests reach this from inside the app, so there's always a way
        // back to browsing without an account.
        leading: Navigator.of(context).canPop()
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(false),
              )
            : null,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: l10n.replayOnboarding,
            icon: const Icon(Icons.tour_rounded),
            onPressed: _replayOnboarding,
          ),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: LanguageSwitcher(),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HeroHeader(isSignUp: _isSignUp),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Sign-up only: first and last name side by side —
                      // together they're the name venues see on a booking
                      // (changeable later in Settings, where a username can
                      // be shown instead).
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: const Cubic(0.23, 1, 0.32, 1),
                        alignment: Alignment.topCenter,
                        child: _isSignUp
                            ? Padding(
                                padding: const EdgeInsets.only(bottom: 18),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: LuxuryField(
                                        controller: _firstNameController,
                                        label: l10n.firstName,
                                        keyboardType: TextInputType.name,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofillHints: const [
                                          AutofillHints.givenName,
                                        ],
                                        enabled: !isLoading,
                                        validator: (value) =>
                                            (value == null ||
                                                value.trim().isEmpty)
                                            ? l10n.firstNameRequired
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: LuxuryField(
                                        controller: _lastNameController,
                                        label: l10n.lastName,
                                        keyboardType: TextInputType.name,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofillHints: const [
                                          AutofillHints.familyName,
                                        ],
                                        enabled: !isLoading,
                                        validator: (value) =>
                                            (value == null ||
                                                value.trim().isEmpty)
                                            ? l10n.lastNameRequired
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      LuxuryField(
                        controller: _emailController,
                        label: l10n.email,
                        keyboardType: TextInputType.emailAddress,
                        enabled: !isLoading,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return l10n.emailRequired;
                          }
                          final emailRegex = RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          );
                          if (!emailRegex.hasMatch(value.trim())) {
                            return l10n.emailInvalid;
                          }
                          return null;
                        },
                      ),
                      // Sign-up only: a mobile number is required to make
                      // an account (venues use it to reach diners about a
                      // booking). Slides open between email and password
                      // when switching modes rather than popping in.
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: const Cubic(0.23, 1, 0.32, 1),
                        alignment: Alignment.topCenter,
                        child: _isSignUp
                            ? Padding(
                                padding: const EdgeInsets.only(top: 18),
                                child: LuxuryField(
                                  controller: _phoneController,
                                  label: l10n.phoneNumber,
                                  hintText: l10n.phoneHint,
                                  prefixText: '$kDefaultDialCode ',
                                  keyboardType: TextInputType.phone,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  enabled: !isLoading,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return l10n.phoneRequired;
                                    }
                                    if (normalizePhoneNumber(value) == null) {
                                      return l10n.phoneInvalid;
                                    }
                                    return null;
                                  },
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                      const SizedBox(height: 18),
                      LuxuryField(
                        controller: _passwordController,
                        label: l10n.password,
                        obscureText: _obscurePassword,
                        enabled: !isLoading,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return l10n.passwordRequired;
                          }
                          if (value.length < 6) {
                            return l10n.passwordTooShort;
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      if (!_isSignUp) ...[
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: colorScheme.primary,
                            ),
                            onPressed: isLoading
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  ),
                            child: Text(l10n.forgotPassword),
                          ),
                        ),
                      ] else
                        const SizedBox(height: 8),
                      const SizedBox(height: 8),
                      GoldButton(
                        label: _isSignUp ? l10n.signUp : l10n.logIn,
                        isLoading: isLoading,
                        onTap: _submit,
                      ),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: Divider(
                              color: colorScheme.outline.withValues(alpha: 0.4),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              l10n.orContinueWith,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Divider(
                              color: colorScheme.outline.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Native Google sign-in: Android and iOS only.
                          if (AuthRepository.isGoogleSignInSupported) ...[
                            _SocialButton(
                              icon: FontAwesomeIcons.google,
                              iconColor: const Color(0xFF4285F4),
                              tooltip: l10n.continueWithGoogle,
                              enabled: !isLoading,
                              onTap: _signInWithGoogle,
                            ),
                            const SizedBox(width: 20),
                          ],
                          _SocialButton(
                            icon: FontAwesomeIcons.facebookF,
                            iconColor: const Color(0xFF1877F2),
                            tooltip: l10n.continueWithFacebook,
                            enabled: !isLoading,
                            onTap: () => ref
                                .read(authControllerProvider.notifier)
                                .signInWithFacebook(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.primary,
                          ),
                          onPressed: isLoading
                              ? null
                              : () => setState(() => _isSignUp = !_isSignUp),
                          child: Text(
                            _isSignUp ? l10n.haveAccount : l10n.noAccount,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark, moody hero: brand mark over a soft gold glow, then the
/// welcome/create-account headline and a short reassurance subtitle.
class _HeroHeader extends StatelessWidget {
  final bool isSignUp;

  const _HeroHeader({required this.isSignUp});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;

    final heroBase = isDark
        ? colorScheme.surface
        : colorScheme.surfaceContainerHigh;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 32),
      color: heroBase,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: heroBase,
                  border: Border.all(color: colorScheme.primary, width: 1.4),
                ),
                alignment: Alignment.center,
                child: Text(
                  'B',
                  style: GoogleFonts.calistoga(
                    fontSize: 28,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'BOOKI',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.75),
                  fontWeight: FontWeight.w600,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                isSignUp ? l10n.signUpTitle : l10n.loginWelcome,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isSignUp ? l10n.signUpSubtitle : l10n.loginSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A text field with its label as a plain line of text sitting above the
/// box — not Material's floating label (which shrinks into the border) —
/// matching the reference design exactly. Filled, rounded, no glow.
class LuxuryField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;
  final String? hintText;
  final String? prefixText;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;

  const LuxuryField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.suffixIcon,
    this.hintText,
    this.prefixText,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
    this.onFieldSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final radius = BorderRadius.circular(16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.85),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        // Semantics label ties the visible Text above to this field for
        // screen readers, since we're deliberately not using Material's
        // own (floating) labelText rendering here.
        Semantics(
          textField: true,
          label: label,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            obscureText: obscureText,
            autocorrect: false,
            enableSuggestions: !obscureText,
            keyboardType: keyboardType,
            autofillHints: autofillHints,
            textCapitalization: textCapitalization,
            validator: validator,
            onFieldSubmitted: onFieldSubmitted,
            style: TextStyle(color: colorScheme.onSurface),
            decoration: InputDecoration(
              suffixIcon: suffixIcon,
              hintText: hintText,
              hintStyle: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              prefixText: prefixText,
              prefixStyle: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
              filled: true,
              fillColor: colorScheme.surfaceContainer,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(
                  color: colorScheme.outline.withValues(alpha: 0.4),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide(color: colorScheme.error),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The gold pill CTA — flat, no glow/shadow.
class GoldButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback onTap;

  const GoldButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.primary.withValues(alpha: 0.85),
          ],
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: isLoading ? null : onTap,
          child: Center(
            child: isLoading
                ? SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : Text(
                    // labelLarge (Inter), not titleMedium — CTA text stays
                    // on the sans body font; Calistoga is for headings only.
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  final FaIconData icon;
  final Color iconColor;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _SocialButton({
    required this.icon,
    required this.iconColor,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: colorScheme.surfaceContainer,
        shape: CircleBorder(
          side: BorderSide(color: colorScheme.outline.withValues(alpha: 0.4)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Center(
              child: FaIcon(
                icon,
                size: 20,
                color: enabled ? iconColor : iconColor.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
