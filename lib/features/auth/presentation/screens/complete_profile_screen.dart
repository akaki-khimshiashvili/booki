// lib/features/auth/presentation/screens/complete_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../../../../core/utils/phone_number.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import 'login_screen.dart';

Future<bool>? _pendingPhoneCheck;

/// The phone screen [_pendingPhoneCheck] is waiting on, once pushed. If
/// it's gone from the navigator without answering (the navigator itself
/// was torn down), that check is dead and must not swallow later ones.
Route<bool>? _phoneRoute;

/// Makes sure the signed-in diner has a mobile number on file, asking for
/// it (full screen, not skippable) when they don't — every account needs
/// one, since venues use it to reach diners about a booking. Accounts made
/// with Google have none at first, and neither do some older ones.
///
/// Called from two places that can fire together right after a sign-in —
/// the root gate (main.dart) and openAuthScreen — so concurrent calls
/// share one screen. Resolves true once there's a number on file, false
/// if the diner logged out instead.
Future<bool> ensurePhoneOnFile(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final container = ProviderScope.containerOf(context, listen: false);
  if (_phoneRoute != null && !_phoneRoute!.isActive) {
    _pendingPhoneCheck = null;
    _phoneRoute = null;
  }
  return _pendingPhoneCheck ??= _ensurePhoneOnFile(navigator, container)
      .whenComplete(() {
        _pendingPhoneCheck = null;
        _phoneRoute = null;
      });
}

Future<bool> _ensurePhoneOnFile(
  NavigatorState navigator,
  ProviderContainer container,
) async {
  if (container.read(currentUserIdProvider) == null) return false;

  final subscription = container.listen(userProfileProvider.future, (_, _) {});
  final UserProfile profile;
  try {
    profile = await subscription.read();
  } catch (_) {
    // Couldn't load the profile (offline): don't hold the diner up — the
    // gate asks again whenever it does load, and the database refuses a
    // booking without a phone regardless.
    return true;
  } finally {
    subscription.close();
  }

  if (profile.hasPhone) return true;
  if (!navigator.mounted) return false;
  final route = _phoneRoute = MaterialPageRoute<bool>(
    fullscreenDialog: true,
    builder: (_) => CompleteProfileScreen(profile: profile),
  );
  return await navigator.push(route) ?? false;
}

/// Name (prefilled — from Google, or sign-up) and mobile number, saved
/// together. The only way out without a number is logging out.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  final UserProfile profile;

  const CompleteProfileScreen({super.key, required this.profile});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _firstNameController = TextEditingController(
    text: widget.profile.firstName ?? '',
  );
  late final _lastNameController = TextEditingController(
    text: widget.profile.lastName ?? '',
  );
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final l10n = AppLocalizations.of(context)!;
    final controller = ref.read(profileUpdateProvider.notifier);
    final saved = await controller.completeProfile(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      phone: _phoneController.text,
    );
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            profileErrorMessage(l10n, controller.lastError) ??
                l10n.completeProfileSaveFailed,
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _logOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (_) {
      // The local session is cleared regardless; see _SessionExpiredScreen.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isSaving = ref.watch(profileUpdateProvider).isLoading;

    // Logged out from here (or the session ended): nothing left to finish.
    ref.listen(currentUserIdProvider, (_, userId) {
      if (userId == null && mounted) Navigator.of(context).pop(false);
    });

    String? required(String? value, String message) =>
        (value == null || value.trim().isEmpty) ? message : null;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            TextButton(
              onPressed: isSaving ? null : _logOut,
              child: Text(l10n.logOut),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.completeProfileTitle,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.completeProfileSubtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.65),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: LuxuryField(
                            controller: _firstNameController,
                            label: l10n.firstName,
                            keyboardType: TextInputType.name,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.givenName],
                            enabled: !isSaving,
                            validator: (v) =>
                                required(v, l10n.firstNameRequired),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LuxuryField(
                            controller: _lastNameController,
                            label: l10n.lastName,
                            keyboardType: TextInputType.name,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.familyName],
                            enabled: !isSaving,
                            validator: (v) =>
                                required(v, l10n.lastNameRequired),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    LuxuryField(
                      controller: _phoneController,
                      label: l10n.phoneNumber,
                      hintText: l10n.phoneHint,
                      prefixText: '$kDefaultDialCode ',
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      enabled: !isSaving,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return l10n.phoneRequired;
                        }
                        if (normalizePhoneNumber(value) == null) {
                          return l10n.phoneInvalid;
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 28),
                    GoldButton(
                      label: l10n.completeProfileContinue,
                      isLoading: isSaving,
                      onTap: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
