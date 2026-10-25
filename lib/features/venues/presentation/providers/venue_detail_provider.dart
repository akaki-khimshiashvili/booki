// lib/features/venues/presentation/providers/venue_detail_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_detail_model.dart';
import 'venue_provider.dart';
import '../../../../core/providers/locale_provider.dart';

// A venue's details, photos and menu are saved on the device for the
// most recently viewed venues — reopening one shows it instantly, then
// refreshes it (see cachedQuery / DiskCache).
final venueDetailProvider = StreamProvider.family
    .autoDispose<VenueDetail, String>((ref, venueId) {
      final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
      final repo = ref.watch(venueRepositoryProvider);
      return repo.watchVenueDetail(
        venueId: venueId,
        languageCode: locale.languageCode,
      );
    });

/// The venue's own booking cutoff before closing; null if it can't be read
/// (the booking sheet then falls back to the app's flat cutoff).
final venueBookingCutoffProvider = FutureProvider.family
    .autoDispose<Duration?, String>((ref, venueId) {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchBookingCutoff(venueId).catchError((_) => null);
    });

final venueMediaProvider = StreamProvider.family
    .autoDispose<List<VenueMediaItem>, String>((ref, venueId) {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.watchVenueMedia(venueId);
    });

final venueDishesProvider = StreamProvider.family
    .autoDispose<List<VenueDish>, String>((ref, venueId) {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.watchVenueDishes(venueId);
    });
