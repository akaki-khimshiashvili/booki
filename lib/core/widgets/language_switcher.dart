// lib/core/widgets/language_switcher.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/locale_provider.dart';
import '../../l10n/generated/app_localizations.dart';

class LanguageSwitcher extends ConsumerWidget {
  const LanguageSwitcher({super.key});

  static const _labels = {'en': 'English', 'ka': 'ქართული'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLocale =
        ref.watch(localeControllerProvider) ?? Localizations.localeOf(context);

    return PopupMenuButton<Locale>(
      icon: const Icon(Icons.language),
      tooltip: AppLocalizations.of(context)!.changeLanguageTooltip,
      onSelected: (locale) {
        ref.read(localeControllerProvider.notifier).setLocale(locale);
      },
      itemBuilder: (context) => supportedLocales.map((locale) {
        final selected = locale.languageCode == currentLocale.languageCode;
        return PopupMenuItem(
          value: locale,
          child: Row(
            children: [
              if (selected)
                const Icon(Icons.check, size: 18)
              else
                const SizedBox(width: 18),
              const SizedBox(width: 8),
              Text(_labels[locale.languageCode]!),
            ],
          ),
        );
      }).toList(),
    );
  }
}
