// lib/features/venues/presentation/providers/venue_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_repository.dart';
import '../../data/venue_model.dart';
import '../../data/venue_map_pin.dart';
import '../../../../core/providers/locale_provider.dart';
import 'package:flutter/material.dart'; // for Locale

final venueRepositoryProvider = Provider<VenueRepository>((ref) {
  return VenueRepository();
});

// Saved on the device: the last known list shows instantly, then the
// fresh one replaces it (see cachedQuery).
final venuesProvider = StreamProvider.autoDispose<List<Venue>>((ref) {
  final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
  final repo = ref.watch(venueRepositoryProvider);
  return repo.watchVenues(languageCode: locale.languageCode);
});

/// Pins for the venue map — every active venue with a location.
final venueMapPinsProvider = StreamProvider.autoDispose<List<VenueMapPin>>((
  ref,
) {
  final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
  final repo = ref.watch(venueRepositoryProvider);
  return repo.watchVenueMapPins(languageCode: locale.languageCode);
});
