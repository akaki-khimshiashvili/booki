// lib/features/venues/presentation/providers/filter_options_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
      final repo = ref.watch(venueRepositoryProvider);
      final rows = await repo.fetchDistricts();
      return rows
          .map((r) => (id: r['id'] as String, name: r['name'] as String))
          .toList();
    });
