// lib/core/utils/cuisine_labels.dart
import '../../l10n/generated/app_localizations.dart';
import 'text_formatting.dart';

/// A cuisine key from the database ("georgian", "bakery_desserts", ...)
/// as the diner reads it in their language. A key added to the database
/// later, before it has a translation here, still shows as tidied-up
/// English rather than as the raw key.
String cuisineLabel(AppLocalizations l10n, String key) => switch (key) {
  'asian' => l10n.cuisineAsian,
  'bakery_desserts' => l10n.cuisineBakeryDesserts,
  'bbq' => l10n.cuisineBbq,
  'burgers' => l10n.cuisineBurgers,
  'fast_food' => l10n.cuisineFastFood,
  'fusion' => l10n.cuisineFusion,
  'georgian' => l10n.cuisineGeorgian,
  'italian' => l10n.cuisineItalian,
  'mediterranean' => l10n.cuisineMediterranean,
  'pizza' => l10n.cuisinePizza,
  'seafood' => l10n.cuisineSeafood,
  'sushi' => l10n.cuisineSushi,
  'vegan' => l10n.cuisineVegan,
  _ => formatEnumLabel(key),
};

/// A venue photo's category ("exterior", "interior") in the diner's
/// language, with the same tidied-up fallback as [cuisineLabel].
String mediaCategoryLabel(AppLocalizations l10n, String key) => switch (key) {
  'exterior' => l10n.mediaExterior,
  'interior' => l10n.mediaInterior,
  _ => formatEnumLabel(key),
};
