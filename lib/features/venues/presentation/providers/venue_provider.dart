// lib/features/venues/presentation/providers/venue_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_repository.dart';
import '../../data/venue_model.dart';
import '../../../../core/providers/locale_provider.dart';
import 'package:flutter/material.dart'; // for Locale

final venueRepositoryProvider = Provider<VenueRepository>((ref) {
  return VenueRepository();
});

final venuesProvider = FutureProvider.autoDispose<List<Venue>>((ref) async {
  final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
  final repo = ref.watch(venueRepositoryProvider);
  return repo.fetchVenues(languageCode: locale.languageCode);
});
