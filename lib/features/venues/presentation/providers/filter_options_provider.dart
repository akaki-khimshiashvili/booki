// lib/features/venues/presentation/providers/filter_options_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart'; // for Locale
import '../../../../core/providers/locale_provider.dart';
import '../../data/venue_detail_model.dart';
import 'venue_provider.dart';

// Cuisines, districts and the dish index are all saved on the device —
// shown instantly from the last saved copy, then refreshed.
final allCuisinesProvider = StreamProvider.autoDispose<List<String>>((ref) {
  final repo = ref.watch(venueRepositoryProvider);
  return repo.watchAllCuisines().map(
    (rows) => rows.map((r) => r['name'] as String).toList(),
  );
});

final districtsProvider =
    StreamProvider.autoDispose<List<({String id, String name})>>((ref) {
      final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
      final repo = ref.watch(venueRepositoryProvider);
      return repo
          .watchDistricts(languageCode: locale.languageCode)
          .map(
            (rows) => rows
                .map((r) => (id: r['id'] as String, name: r['name'] as String))
                .toList(),
          );
    });

/// Every venue's dishes, grouped by venue id — lets the venue list's
/// search bar match "khinkali" against whichever venues actually serve it,
/// not only against venue titles, and then show *which* dish matched right
/// on that venue's card ([filteredVenuesProvider] reads this alongside the
/// title match). Loading this is non-blocking for the venue list itself:
/// search just quietly gains food-name matching once it resolves, rather
/// than the whole list waiting on it.
final venueDishIndexProvider =
    StreamProvider.autoDispose<Map<String, List<VenueDishMatch>>>((ref) {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.watchAllDishSummaries().map((dishes) {
        final byVenue = <String, List<VenueDishMatch>>{};
        for (final dish in dishes) {
          (byVenue[dish.venueId] ??= []).add(dish);
        }
        return byVenue;
      });
    });
