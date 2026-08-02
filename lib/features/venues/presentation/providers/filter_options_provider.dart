// lib/features/venues/presentation/providers/filter_options_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart'; // for Locale
import '../../../../core/providers/locale_provider.dart';
import 'venue_provider.dart';

final allCuisinesProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final repo = ref.watch(venueRepositoryProvider);
  final rows = await repo.fetchAllCuisines();
  return rows.map((r) => r['name'] as String).toList();
});

final districtsProvider =
    FutureProvider.autoDispose<List<({String id, String name})>>((ref) async {
      final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
      final repo = ref.watch(venueRepositoryProvider);
      final rows = await repo.fetchDistricts(languageCode: locale.languageCode);
      return rows
          .map((r) => (id: r['id'] as String, name: r['name'] as String))
          .toList();
    });
