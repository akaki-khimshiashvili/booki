// lib/features/auth/presentation/screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth_failure_message.dart';
import '../providers/auth_provider.dart';
import '../../data/auth_repository.dart';
import '../../data/remember_me.dart';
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
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    RememberMe.load().then((value) {
      if (mounted) setState(() => _rememberMe = value);
    });
  }

  void _setRememberMe(bool value) {
    HapticsService.tap();
    setState(() => _rememberMe = value);
    RememberMe.save(value);
  }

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
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AuthHeader(isSignUp: _isSignUp),
                const SizedBox(height: 28),
                _AuthModeTabs(
                  isSignUp: _isSignUp,
                  logInLabel: l10n.logIn,
                  signUpLabel: l10n.signUp,
                  onChanged: isLoading
                      ? null
                      : (signUp) {
                          if (signUp == _isSignUp) return;
                          HapticsService.tap();
                          setState(() => _isSignUp = signUp);
                        },
                ),
                const SizedBox(height: 24),
                // Sign-up only: first and last name side by side —
                // together they're the name venues see on a booking
                // (changeable later in Settings, where a username can be
                // shown instead).
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: const Cubic(0.23, 1, 0.32, 1),
                  alignment: Alignment.topCenter,
                  child: _isSignUp
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: LuxuryField(
                                  controller: _firstNameController,
                                  label: l10n.firstName,
                                  icon: Icons.person_outline_rounded,
                                  keyboardType: TextInputType.name,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [
                                    AutofillHints.givenName,
                                  ],
                                  enabled: !isLoading,
                                  validator: (value) =>
                                      (value == null || value.trim().isEmpty)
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
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [
                                    AutofillHints.familyName,
                                  ],
                                  enabled: !isLoading,
                                  validator: (value) =>
                                      (value == null || value.trim().isEmpty)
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
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  enabled: !isLoading,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return l10n.emailRequired;
                    }
                    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                    if (!emailRegex.hasMatch(value.trim())) {
                      return l10n.emailInvalid;
                    }
                    return null;
                  },
                ),
                // Sign-up only: a mobile number is required to make an
                // account (venues use it to reach diners about a booking).
                // Slides open between email and password when switching
                // modes rather than popping in.
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: const Cubic(0.23, 1, 0.32, 1),
                  alignment: Alignment.topCenter,
                  child: _isSignUp
                      ? Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: LuxuryField(
                            controller: _phoneController,
                            label: l10n.phoneNumber,
                            icon: Icons.phone_outlined,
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
                const SizedBox(height: 14),
                LuxuryField(
                  controller: _passwordController,
                  label: l10n.password,
                  icon: Icons.lock_outline_rounded,
                  obscureText: _obscurePassword,
                  autofillHints: [
                    _isSignUp
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  enabled: !isLoading,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: colorScheme.primary,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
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
                const SizedBox(height: 8),
                Row(
                  children: [
                    _RememberMeToggle(
                      value: _rememberMe,
                      label: l10n.rememberMe,
                      onChanged: isLoading ? null : _setRememberMe,
                    ),
                    const Spacer(),
                    if (!_isSignUp)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: colorScheme.primary,
                          textStyle: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: isLoading
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordScreen(),
                                ),
                              ),
                        child: Text(l10n.forgotPassword),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                GoldButton(
                  label: _isSignUp ? l10n.signUp : l10n.logIn,
                  isLoading: isLoading,
                  onTap: _submit,
                ),
                // Native Google sign-in: Android and iOS only — elsewhere
                // there's no alternative to offer, so no divider either.
                if (AuthRepository.isGoogleSignInSupported) ...[
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: Divider(color: colorScheme.outlineVariant),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          l10n.orDivider,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(color: colorScheme.outlineVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _SocialButton(
                    icon: FontAwesomeIcons.google,
                    iconColor: const Color(0xFF4285F4),
                    label: l10n.continueWithGoogle,
                    tooltip: l10n.continueWithGoogle,
                    enabled: !isLoading,
                    onTap: _signInWithGoogle,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand tile, then the welcome/create-account headline and a short
/// subtitle — centered, quiet, on the plain page background.
class _AuthHeader extends StatelessWidget {
  final bool isSignUp;

  const _AuthHeader({required this.isSignUp});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: colorScheme.primary,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: Text(
            'B',
            style: GoogleFonts.fraunces(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: colorScheme.onPrimary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          isSignUp ? l10n.signUpTitle : l10n.loginWelcome,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isSignUp ? l10n.signUpSubtitle : l10n.loginSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Log in / Sign up segmented switch: a sliding accent pill inside a
/// tinted track.
class _AuthModeTabs extends StatelessWidget {
  final bool isSignUp;
  final String logInLabel;
  final String signUpLabel;
  final ValueChanged<bool>? onChanged;

  const _AuthModeTabs({
    required this.isSignUp,
    required this.logInLabel,
    required this.signUpLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Widget tab(String label, bool signUp) {
      final selected = signUp == isSignUp;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null ? null : () => onChanged!(signUp),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: theme.textTheme.labelLarge!.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: const Cubic(0.23, 1, 0.32, 1),
            alignment: isSignUp ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Row(children: [tab(logInLabel, false), tab(signUpLabel, true)]),
        ],
      ),
    );
  }
}

class _RememberMeToggle extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  const _RememberMeToggle({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: value,
                onChanged: onChanged == null ? null : (v) => onChanged!(v!),
                activeColor: colorScheme.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: colorScheme.outline, width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's text field: an outlined rounded box with an optional accent
/// icon on the left and its label sitting small inside the box, above the
/// value. Shared by sign-in, sign-up and complete-profile.
class LuxuryField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData? icon;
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
    this.icon,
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
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(14);

    InputBorder box(Color color, [double width = 1]) => _BoxInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color, width: width),
    );

    return TextFormField(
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
      style: theme.textTheme.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        floatingLabelStyle: theme.textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
        prefixIcon: icon == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                child: Icon(icon, color: colorScheme.primary, size: 22),
              ),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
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
        fillColor: isDark
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest,
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 12),
        border: box(colorScheme.outlineVariant),
        enabledBorder: box(colorScheme.outlineVariant),
        disabledBorder: box(colorScheme.outlineVariant.withValues(alpha: 0.5)),
        focusedBorder: box(colorScheme.primary, 1.5),
        errorBorder: box(colorScheme.error),
        focusedErrorBorder: box(colorScheme.error, 1.5),
      ),
    );
  }
}

/// A full rounded-rectangle stroke that, unlike [OutlineInputBorder],
/// doesn't notch a gap for the label — so the floating label stays inside
/// the box, above the value.
class _BoxInputBorder extends InputBorder {
  final BorderRadius borderRadius;

  const _BoxInputBorder({
    required this.borderRadius,
    super.borderSide = const BorderSide(),
  });

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);

  @override
  _BoxInputBorder copyWith({BorderSide? borderSide}) => _BoxInputBorder(
    borderRadius: borderRadius,
    borderSide: borderSide ?? this.borderSide,
  );

  @override
  ShapeBorder scale(double t) => _BoxInputBorder(
    borderRadius: borderRadius * t,
    borderSide: borderSide.scale(t),
  );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()
        ..addRRect(borderRadius.toRRect(rect).deflate(borderSide.strokeInset));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(borderRadius.toRRect(rect));

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (borderSide.style == BorderStyle.none) return;
    canvas.drawRRect(
      borderRadius.toRRect(rect).inflate(borderSide.strokeOffset / 2),
      borderSide.toPaint(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _BoxInputBorder &&
      other.borderSide == borderSide &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(borderSide, borderRadius);
}

/// The primary CTA — a solid accent block with rounded corners, matching
/// the fields and the mode switch.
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
    final radius = BorderRadius.circular(14);

    return SizedBox(
      height: 56,
      child: Material(
        color: colorScheme.primary,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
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
                    // labelLarge (Lato), not titleMedium — CTA text stays
                    // on the sans body font; Fraunces is for headings only.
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
  final String label;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _SocialButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(14);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(
                  icon,
                  size: 20,
                  color: enabled ? iconColor : iconColor.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface.withValues(
                      alpha: enabled ? 1 : 0.4,
                    ),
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
