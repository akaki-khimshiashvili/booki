// lib/features/settings/presentation/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/providers/theme_provider.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../../../core/providers/haptics_provider.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/editable_text_tile.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';
import '../../../onboarding/presentation/screens/cuisine_interest_screen.dart';
import '../../../onboarding/presentation/screens/onboarding_screen.dart';
import '../providers/profile_provider.dart';
import '../widgets/delete_account_dialog.dart';
import '../../../../core/widgets/load_error_view.dart';

const _themeModes = [ThemeMode.light, ThemeMode.dark, ThemeMode.system];

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _languageLabels = {'en': 'English', 'ka': 'ქართული'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final themeMode = ref.watch(themeControllerProvider);
    final locale =
        ref.watch(localeControllerProvider) ?? Localizations.localeOf(context);
    final profileAsync = ref.watch(userProfileProvider);
    final signedIn = ref.watch(isSignedInProvider);
    final hapticsEnabled = ref.watch(hapticsControllerProvider);

    final themeIndex = _themeModes.indexOf(themeMode);
    final languageIndex = supportedLocales.indexWhere(
      (l) => l.languageCode == locale.languageCode,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          0,
          8,
          0,
          16 + AppBottomNav.reservedHeight(context),
        ),
        children: [
          // Every grouped card below shares one language: a flat,
          // no-shadow surface (this app's own card convention, kept
          // consistent rather than reinvented) that reads as the
          // instantly-familiar iOS "inset grouped" settings list
          // (apple-design §16 — build on what people already know).
          _SettingsSection(
            title: l10n.accountSectionTitle,
            // A guest has no account details to show — the same spot
            // offers to create one or log in instead.
            child: !signedIn
                ? const GuestAuthPrompt(
                    reason: AuthPromptReason.account,
                    compact: true,
                  )
                : profileAsync.when(
                    data: (profile) => _SettingsRows([
                      _AccountHeader(profile: profile),
                      EditableTextTile(
                        label: l10n.firstName,
                        value: profile.firstName,
                        placeholder: l10n.addFirstNameHint,
                        maxLength: 50,
                        onSave: (newValue) => ref
                            .read(profileUpdateProvider.notifier)
                            .updateFirstName(newValue),
                      ),
                      EditableTextTile(
                        label: l10n.lastName,
                        value: profile.lastName,
                        placeholder: l10n.addLastNameHint,
                        maxLength: 50,
                        onSave: (newValue) => ref
                            .read(profileUpdateProvider.notifier)
                            .updateLastName(newValue),
                      ),
                      EditableTextTile(
                        label: l10n.usernameLabel,
                        value: profile.username,
                        placeholder: l10n.chooseUsernameHint,
                        prefixText: '@',
                        maxLength: 32,
                        validator: (value) =>
                            value.isEmpty || usernamePattern.hasMatch(value)
                            ? null
                            : l10n.usernameRules,
                        failureMessage: () => profileErrorMessage(
                          l10n,
                          ref.read(profileUpdateProvider.notifier).lastError,
                        ),
                        onSave: (newValue) => ref
                            .read(profileUpdateProvider.notifier)
                            .updateUsername(newValue),
                      ),
                      // Shown to venue staff alongside a booking request so they
                      // can actually reach the diner, same as they already can
                      // for a manual walk-in booking.
                      EditableTextTile(
                        label: l10n.phoneNumber,
                        value: profile.phone,
                        placeholder: l10n.addPhoneNumberHint,
                        keyboardType: TextInputType.phone,
                        maxLength: 30,
                        failureMessage: () => profileErrorMessage(
                          l10n,
                          ref.read(profileUpdateProvider.notifier).lastError,
                        ),
                        onSave: (newValue) => ref
                            .read(profileUpdateProvider.notifier)
                            .updatePhone(newValue),
                      ),
                      _NameDisplayPicker(profile: profile),
                      PressFeedback(
                        child: ListTile(
                          leading: const Icon(Icons.restaurant_menu),
                          title: Text(l10n.changeInterests),
                          subtitle: profile.cuisineInterests.isNotEmpty
                              ? Text(
                                  l10n.interestsSelectedCount(
                                    profile.cuisineInterests.length,
                                  ),
                                )
                              : null,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            HapticsService.tap();
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CuisineInterestScreen(
                                  isOnboarding: false,
                                  initialSelection: profile.cuisineInterests,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ]),
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (err, _) => LoadErrorView(
                      error: err,
                      onRetry: () => ref.invalidate(userProfileProvider),
                    ),
                  ),
          ),

          // Theme and language each collapse from three/two stacked list
          // rows into one segmented pill — the same spring-driven sliding
          // capsule used for the filter sheet's Cuisine/District switcher,
          // so picking among a few mutually-exclusive options feels and
          // moves the same way everywhere in the app.
          _SettingsSection(
            title: l10n.appearance,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: PillTabBar(
                labels: [l10n.lightMode, l10n.darkMode, l10n.systemMode],
                activeIndex: themeIndex < 0 ? 2 : themeIndex,
                onChanged: (i) {
                  HapticsService.tap();
                  ref
                      .read(themeControllerProvider.notifier)
                      .setThemeMode(_themeModes[i]);
                },
              ),
            ),
          ),

          _SettingsSection(
            title: l10n.language,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: PillTabBar(
                labels: supportedLocales
                    .map((l) => _languageLabels[l.languageCode]!)
                    .toList(),
                activeIndex: languageIndex < 0 ? 0 : languageIndex,
                onChanged: (i) {
                  HapticsService.tap();
                  ref
                      .read(localeControllerProvider.notifier)
                      .setLocale(supportedLocales[i]);
                },
              ),
            ),
          ),

          _SettingsSection(
            title: l10n.haptics,
            child: SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: Text(l10n.hapticFeedback),
              value: hapticsEnabled,
              onChanged: (value) => ref
                  .read(hapticsControllerProvider.notifier)
                  .setEnabled(value),
            ),
          ),

          // Lets anyone re-see the pre-login welcome flow on demand — it
          // only ever shows once per device otherwise (OnboardingGate in
          // main.dart), so without this there'd be no way back to it at
          // all. Just a normal push, same as LoginScreen's own replay
          // icon — no sign-out needed, since this is only ever a replay,
          // never the real first-run gating flow.
          _SettingsSection(
            child: _SettingsRows([
              PressFeedback(
                child: ListTile(
                  leading: const Icon(Icons.tour_rounded),
                  title: Text(l10n.replayOnboarding),
                  onTap: () {
                    HapticsService.tap();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        fullscreenDialog: true,
                        builder: (_) => OnboardingScreen(
                          // Sign-up mode only means something on the login
                          // screen this flow doesn't lead to from here —
                          // every exit (Skip, Get started, or the log-in
                          // link) just closes the replay and returns here.
                          onFinished: (_) => Navigator.of(context).pop(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),

          // No header on the destructive group — its red tint already
          // says everything a label would (apple-design §16: if a control
          // still needs a label to explain it, the mapping is weak).
          if (signedIn)
            _SettingsSection(
              child: _SettingsRows([
                PressFeedback(
                  child: ListTile(
                    leading: Icon(
                      Icons.logout,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      l10n.logOut,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    onTap: () async {
                      HapticsService.tap();
                      await ref.read(authRepositoryProvider).signOut();
                      if (context.mounted) {
                        Navigator.of(
                          context,
                          rootNavigator: true,
                        ).popUntil((route) => route.isFirst);
                      }
                    },
                  ),
                ),
                PressFeedback(
                  child: ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    title: Text(
                      l10n.deleteAccount,
                      style: const TextStyle(color: Colors.red),
                    ),
                    onTap: () {
                      HapticsService.tap();
                      showDeleteAccountDialog(context, ref);
                    },
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// One grouped card: an optional section label above a flat, rounded
/// surface — the app's own no-shadow card language, not a new material.
class _SettingsSection extends StatelessWidget {
  final String? title;
  final Widget child;

  const _SettingsSection({this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                title!,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          Material(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Stacks rows inside a [_SettingsSection] with a hairline divider between
/// them, inset to start where each row's title text starts rather than
/// running full-bleed edge to edge — the same "not a hard divider drawn on
/// top" restraint used on the favorites card's photo/action seam.
class _SettingsRows extends StatelessWidget {
  final List<Widget> rows;

  const _SettingsRows(this.rows);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final entry in rows.indexed) ...[
          if (entry.$1 > 0)
            Divider(
              height: 1,
              indent: 56,
              color: colorScheme.outline.withValues(alpha: 0.12),
            ),
          entry.$2,
        ],
      ],
    );
  }
}

/// Top of the Account card: who you are to everyone else. The big line is
/// your public name — exactly what venues and other diners see, so a
/// change to the "Show my name as" choice below is reflected right here —
/// with your email under it.
class _AccountHeader extends StatelessWidget {
  final UserProfile profile;

  const _AccountHeader({required this.profile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = profile.publicName;
    final hasName = name != null && name.isNotEmpty;
    final initialsSource = profile.nameDisplay == NameDisplay.username
        ? (profile.username ?? '')
        : '${profile.firstName ?? ''} ${profile.lastName ?? ''}';
    final initials = initialsSource
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first.toUpperCase())
        .join();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: initials.isEmpty
                ? Icon(Icons.person_rounded, color: colorScheme.primary)
                : Text(
                    initials,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    hasName
                        ? name
                        : AppLocalizations.of(context)!.addYourNameHint,
                    key: ValueKey(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: hasName ? null : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Show my name as": full name or @username — what venues see on a
/// booking and what appears on the diner's reviews. The username side
/// stays tappable even before one is set, but says why it can't switch
/// yet instead of silently doing nothing.
class _NameDisplayPicker extends ConsumerWidget {
  final UserProfile profile;

  const _NameDisplayPicker({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final hasUsername = profile.username != null;
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.showMyNameAs,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          PillTabBar(
            labels: [
              l10n.fullNameOption,
              hasUsername ? '@${profile.username}' : l10n.usernameLabel,
            ],
            activeIndex: profile.nameDisplay == NameDisplay.username ? 1 : 0,
            onChanged: (i) {
              final choice = i == 1
                  ? NameDisplay.username
                  : NameDisplay.fullName;
              if (choice == profile.nameDisplay) return;
              if (choice == NameDisplay.username && !hasUsername) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.addUsernameFirst)));
                return;
              }
              HapticsService.tap();
              ref
                  .read(profileUpdateProvider.notifier)
                  .updateNameDisplay(choice);
            },
          ),
          const SizedBox(height: 8),
          Text(
            l10n.nameDisplayHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
