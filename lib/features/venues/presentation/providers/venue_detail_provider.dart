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
