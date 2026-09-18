// lib/features/offers/presentation/providers/offer_filter_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/providers/user_location_provider.dart';
import '../../data/offer_model.dart';
import 'offer_provider.dart';

/// The Offers tab's quick filters — mutually exclusive, same "tap again to
/// clear" behavior as the venue list's "Top rated" quick filter. Each one
/// both narrows *and* re-sorts the list around what it's named after,
/// rather than just re-sorting the full set, so e.g. "Ending soon" doesn't
/// still surface an offer that ends next month down at the bottom.
enum OfferQuickFilter { nearMe, endingSoon, topRated, newest }

class OfferFilters {
  final String searchQuery;
  final OfferQuickFilter? quickFilter;

  const OfferFilters({this.searchQuery = '', this.quickFilter});

  OfferFilters copyWith({
    String? searchQuery,
    OfferQuickFilter? quickFilter,
    bool clearQuickFilter = false,
  }) {
    return OfferFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      quickFilter: clearQuickFilter ? null : (quickFilter ?? this.quickFilter),
    );
  }

  bool get isActive => searchQuery.isNotEmpty || quickFilter != null;
}

final offerFilterProvider =
    StateNotifierProvider.autoDispose<OfferFilterController, OfferFilters>(
      (ref) => OfferFilterController(),
    );

class OfferFilterController extends StateNotifier<OfferFilters> {
  OfferFilterController() : super(const OfferFilters());

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void toggleQuickFilter(OfferQuickFilter filter) {
    state = state.quickFilter == filter
        ? state.copyWith(clearQuickFilter: true)
        : state.copyWith(quickFilter: filter);
  }
}

/// One row in the Offers list — [distanceMeters] is only populated while
/// the "Near me" quick filter is active (that's also the only time the
/// device's location is requested at all; opening the Offers tab never
/// prompts for location on its own).
class OfferListItem {
  final Offer offer;
  final double? distanceMeters;

  const OfferListItem({required this.offer, this.distanceMeters});
}

double _distance(Position from, Offer offer) {
  if (offer.latitude == null || offer.longitude == null) {
    return double.infinity;
  }
  return Geolocator.distanceBetween(
    from.latitude,
    from.longitude,
    offer.latitude!,
    offer.longitude!,
  );
}

final filteredOffersProvider =
    Provider.autoDispose<AsyncValue<List<OfferListItem>>>((ref) {
      final offersAsync = ref.watch(offersProvider);
      final filters = ref.watch(offerFilterProvider);

      // Only watched (and thus only ever requests the location permission)
      // while "Near me" is actually selected.
      final userPosition = filters.quickFilter == OfferQuickFilter.nearMe
          ? ref.watch(userPositionProvider).valueOrNull
          : null;

      return offersAsync.whenData((allOffers) {
        var offers = allOffers;

        if (filters.searchQuery.isNotEmpty) {
          final query = filters.searchQuery.toLowerCase();
          offers = offers
              .where(
                (o) =>
                    o.venueTitle.toLowerCase().contains(query) ||
                    o.title.toLowerCase().contains(query),
              )
              .toList();
        }

        switch (filters.quickFilter) {
          case OfferQuickFilter.endingSoon:
            offers = offers.where((o) => o.isEndingSoon).toList()
              ..sort((a, b) => a.endDate.compareTo(b.endDate));
          case OfferQuickFilter.newest:
            offers = offers.where((o) => o.isNew).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          case OfferQuickFilter.topRated:
            offers = [...offers]
              ..sort((a, b) => b.venueRatingAvg.compareTo(a.venueRatingAvg));
          case OfferQuickFilter.nearMe:
            if (userPosition != null) {
              offers = [...offers]..sort(
                (a, b) => _distance(
                  userPosition,
                  a,
                ).compareTo(_distance(userPosition, b)),
              );
            }
          case null:
            break;
        }

        return offers
            .map(
              (o) => OfferListItem(
                offer: o,
                distanceMeters: userPosition != null
                    ? _distance(userPosition, o)
                    : null,
              ),
            )
            .toList();
      });
    });
