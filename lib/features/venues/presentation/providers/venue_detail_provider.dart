// lib/features/venues/presentation/providers/venue_detail_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_detail_model.dart';
import 'venue_provider.dart';
import '../../../../core/providers/locale_provider.dart';

final venueDetailProvider = FutureProvider.family
    .autoDispose<VenueDetail, String>((ref, venueId) async {
      final locale = ref.watch(localeControllerProvider) ?? const Locale('en');
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchVenueDetail(
        venueId: venueId,
        languageCode: locale.languageCode,
      );
    });

final venueMediaProvider = FutureProvider.family
    .autoDispose<List<VenueMediaItem>, String>((ref, venueId) async {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchVenueMedia(venueId);
    });

final venueDishesProvider = FutureProvider.family
    .autoDispose<List<VenueDish>, String>((ref, venueId) async {
      final repo = ref.watch(venueRepositoryProvider);
      return repo.fetchVenueDishes(venueId);
    });
