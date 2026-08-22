// lib/features/settings/presentation/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/providers/theme_provider.dart';
import '../../../../core/providers/locale_provider.dart';
import '../../../../core/providers/haptics_provider.dart';
import '../../../../core/widgets/editable_text_tile.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../onboarding/presentation/screens/cuisine_interest_screen.dart';
import '../providers/profile_provider.dart';
import '../widgets/delete_account_dialog.dart';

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
    final hapticsEnabled = ref.watch(hapticsControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: EdgeInsets.only(bottom: AppBottomNav.reservedHeight(context)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Account',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          profileAsync.when(
            data: (profile) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Email',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        profile.email,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                EditableTextTile(
                  label: 'Name',
                  value: profile.fullName,
                  placeholder: 'Add your name',
                  maxLength: 50,
                  onSave: (newValue) => ref
                      .read(profileUpdateProvider.notifier)
                      .updateFullName(newValue),
                ),
                ListTile(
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
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CuisineInterestScreen(
                        isOnboarding: false,
                        initialSelection: profile.cuisineInterests,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Failed to load profile: $err'),
            ),
          ),

          const SizedBox(height: 32),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.appearance,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          _ThemeOptionTile(
            label: l10n.lightMode,
            icon: Icons.light_mode_outlined,
            selected: themeMode == ThemeMode.light,
            onTap: () => ref
                .read(themeControllerProvider.notifier)
                .setThemeMode(ThemeMode.light),
          ),
          _ThemeOptionTile(
            label: l10n.darkMode,
            icon: Icons.dark_mode_outlined,
            selected: themeMode == ThemeMode.dark,
            onTap: () => ref
                .read(themeControllerProvider.notifier)
                .setThemeMode(ThemeMode.dark),
          ),
          _ThemeOptionTile(
            label: l10n.systemMode,
            icon: Icons.settings_suggest_outlined,
            selected: themeMode == ThemeMode.system,
            onTap: () => ref
                .read(themeControllerProvider.notifier)
                .setThemeMode(ThemeMode.system),
          ),

          const SizedBox(height: 32),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.language,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          ...supportedLocales.map((loc) {
            final selected = loc.languageCode == locale.languageCode;
            return ListTile(
              leading: const Icon(Icons.language),
              title: Text(_languageLabels[loc.languageCode]!),
              trailing: selected
                  ? Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : null,
              onTap: () =>
                  ref.read(localeControllerProvider.notifier).setLocale(loc),
            );
          }),

          const SizedBox(height: 32),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.haptics,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration),
            title: Text(l10n.hapticFeedback),
            value: hapticsEnabled,
            onChanged: (value) =>
                ref.read(hapticsControllerProvider.notifier).setEnabled(value),
          ),

          const SizedBox(height: 32),

          ListTile(
            leading: Icon(
              Icons.logout,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              l10n.logOut,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () async {
              await ref.read(authRepositoryProvider).signOut();
              if (context.mounted) {
                Navigator.of(
                  context,
                  rootNavigator: true,
                ).popUntil((route) => route.isFirst);
              }
            },
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text(
              'Delete Account',
              style: TextStyle(color: Colors.red),
            ),
            onTap: () => showDeleteAccountDialog(context, ref),
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: selected
          ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
          : null,
      onTap: onTap,
    );
  }
}
