// lib/features/venues/presentation/providers/venue_filter_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/utils/price_tiers.dart';
import '../../data/venue_detail_model.dart';
import '../../data/venue_model.dart';
import 'filter_options_provider.dart';
import 'venue_provider.dart';
import 'package:flutter/material.dart';

enum VenueSortOption {
  recommended,
  ratingHighToLow,
  priceLowToHigh,
  priceHighToLow,
}

// Sorts by cost per customer — venues with no cost at all always sort
// last, in either direction, rather than clumping at the front on a
// low-to-high sort.
int _compareCost(double? a, double? b, {required bool ascending}) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return ascending ? a.compareTo(b) : b.compareTo(a);
}

class VenueFilters {
  final String searchQuery;
  final Set<String> selectedCuisines;
  final CostBracket? costBracket;
  final Set<String> selectedDistrictIds;
  final RangeValues? hourlyRateRange;
  final VenueSortOption sortOption;

  const VenueFilters({
    this.searchQuery = '',
    this.selectedCuisines = const {},
    this.costBracket,
    this.selectedDistrictIds = const {},
    this.hourlyRateRange,
    this.sortOption = VenueSortOption.recommended,
  });

  VenueFilters copyWith({
    String? searchQuery,
    Set<String>? selectedCuisines,
    CostBracket? costBracket,
    bool clearCostBracket = false,
    Set<String>? selectedDistrictIds,
    RangeValues? hourlyRateRange,
    bool clearHourlyRate = false,
    VenueSortOption? sortOption,
  }) {
    return VenueFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCuisines: selectedCuisines ?? this.selectedCuisines,
      costBracket: clearCostBracket ? null : (costBracket ?? this.costBracket),
      selectedDistrictIds: selectedDistrictIds ?? this.selectedDistrictIds,
      hourlyRateRange: clearHourlyRate
          ? null
          : (hourlyRateRange ?? this.hourlyRateRange),
      sortOption: sortOption ?? this.sortOption,
    );
  }

  bool get isActive =>
      searchQuery.isNotEmpty ||
      selectedCuisines.isNotEmpty ||
      costBracket != null ||
      selectedDistrictIds.isNotEmpty ||
      hourlyRateRange != null ||
      sortOption != VenueSortOption.recommended;

  int get activeCount =>
      (searchQuery.isNotEmpty ? 1 : 0) +
      (selectedCuisines.isNotEmpty ? 1 : 0) +
      (costBracket != null ? 1 : 0) +
      (selectedDistrictIds.isNotEmpty ? 1 : 0) +
      (hourlyRateRange != null ? 1 : 0) +
      (sortOption != VenueSortOption.recommended ? 1 : 0);
}

// One filter-state instance per category screen (keyed by category title)
final venueFilterProvider = StateNotifierProvider.family
    .autoDispose<VenueFilterController, VenueFilters, String>(
      (ref, categoryKey) => VenueFilterController(),
    );

class VenueFilterController extends StateNotifier<VenueFilters> {
  VenueFilterController() : super(const VenueFilters());

  void setSearchQuery(String query) =>
      state = state.copyWith(searchQuery: query);

  void setSortOption(VenueSortOption option) {
    state = state.copyWith(sortOption: option);
  }

  void toggleCuisine(String cuisine) {
    final updated = Set<String>.from(state.selectedCuisines);
    updated.contains(cuisine) ? updated.remove(cuisine) : updated.add(cuisine);
    state = state.copyWith(selectedCuisines: updated);
  }

  /// Picks [bracket], or clears it when it's the one already picked.
  void toggleCostBracket(CostBracket bracket) {
    state = state.costBracket == bracket
        ? state.copyWith(clearCostBracket: true)
        : state.copyWith(costBracket: bracket);
  }

  void toggleDistrict(String districtId) {
    final updated = Set<String>.from(state.selectedDistrictIds);
    updated.contains(districtId)
        ? updated.remove(districtId)
        : updated.add(districtId);
    state = state.copyWith(selectedDistrictIds: updated);
  }

  void clearDistricts() =>
      state = state.copyWith(selectedDistrictIds: const {});

  void setHourlyRateRange(RangeValues? range) {
    state = range == null
        ? state.copyWith(clearHourlyRate: true)
        : state.copyWith(hourlyRateRange: range);
  }

  void reset() => state = const VenueFilters();
}

// Plain class instead of a record type — avoids generic/record parsing
// ambiguity as a Provider.family argument
class FilteredVenuesArgs {
  final String categoryKey;
  final List<String> categories;

  const FilteredVenuesArgs({
    required this.categoryKey,
    required this.categories,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FilteredVenuesArgs &&
        other.categoryKey == categoryKey &&
        _listEquals(other.categories, categories);
  }

  @override
  int get hashCode => Object.hash(categoryKey, Object.hashAll(categories));

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// One row in the venue list. [matchedDishes] is non-empty only when the
/// active search query matched this venue via one or more dishes on its
/// menu rather than (or in addition to) its own title — e.g. "carbonara"
/// matching three different carbonara dishes at the same venue.
/// [VenueCard] uses it to surface those specific dishes on the card, so a
/// food-name search doesn't just silently pull venues in; it shows
/// *which* dishes it found.
class VenueListItem {
  final Venue venue;
  final List<VenueDishMatch> matchedDishes;

  /// The lower-cased search the dishes matched, so the card can show each
  /// dish in the language it was found in (see VenueDishMatch.nameFor).
  final String matchedQuery;

  const VenueListItem({
    required this.venue,
    this.matchedDishes = const [],
    this.matchedQuery = '',
  });
}

// Every dish matching the query, photo-bearing ones first — a richer set
// to lead the card's (capped) display with — rather than just whatever
// order the dish list happens to already be in.
List<VenueDishMatch> _matchingDishes(
  List<VenueDishMatch>? dishes,
  String query,
) {
  if (dishes == null) return const [];
  final matches = dishes.where((dish) => dish.matches(query)).toList();
  matches.sort((a, b) {
    final aHasPhoto = a.photoUrl != null;
    final bHasPhoto = b.photoUrl != null;
    if (aHasPhoto == bHasPhoto) return 0;
    return aHasPhoto ? -1 : 1;
  });
  return matches;
}

// Applies filters + category scoping to the full venue list
final filteredVenuesProvider = Provider.family
    .autoDispose<AsyncValue<List<VenueListItem>>, FilteredVenuesArgs>((
      ref,
      args,
    ) {
      final venuesAsync = ref.watch(venuesProvider);
      final filters = ref.watch(venueFilterProvider(args.categoryKey));
      // Loading/failing quietly falls back to an empty index rather than
      // blocking the venue list on it — search still works on venue
      // titles immediately and just gains food-name matching once this
      // resolves (see venueDishIndexProvider's doc comment).
      final dishIndex =
          ref.watch(venueDishIndexProvider).valueOrNull ?? const {};

      return venuesAsync.whenData((allVenues) {
        final scoped = allVenues
            .where((v) => args.categories.contains(v.primaryCategory))
            .toList();

        List<VenueListItem> items;
        if (filters.searchQuery.isEmpty) {
          items = scoped.map((v) => VenueListItem(venue: v)).toList();
        } else {
          final query = filters.searchQuery.toLowerCase();
          items = scoped
              .map((v) {
                final titleMatch = v.title.toLowerCase().contains(query);
                final dishMatches = _matchingDishes(dishIndex[v.id], query);
                if (!titleMatch && dishMatches.isEmpty) return null;
                return VenueListItem(
                  venue: v,
                  matchedDishes: dishMatches,
                  matchedQuery: query,
                );
              })
              .whereType<VenueListItem>()
              .toList();
        }

        if (filters.selectedCuisines.isNotEmpty) {
          items = items
              .where(
                (item) =>
                    item.venue.cuisines.any(filters.selectedCuisines.contains),
              )
              .toList();
        }

        if (filters.costBracket case final bracket?) {
          items = items.where((item) {
            final cost = item.venue.costPerCustomer;
            return cost != null && bracket.contains(cost);
          }).toList();
        }

        if (filters.selectedDistrictIds.isNotEmpty) {
          items = items
              .where(
                (item) =>
                    item.venue.districtId != null &&
                    filters.selectedDistrictIds.contains(item.venue.districtId),
              )
              .toList();
        }

        if (filters.hourlyRateRange != null) {
          items = items.where((item) {
            final rate = item.venue.hourlyRate;
            if (rate == null) return false;
            return rate >= filters.hourlyRateRange!.start &&
                rate <= filters.hourlyRateRange!.end;
          }).toList();
        }

        // One comparator, not two separate sort passes — List.sort() isn't
        // guaranteed stable in Dart, so a second unconditional sort (open
        // venues first) run after the rating/price sort would silently
        // scramble whatever order that first sort had just produced
        // within each open/closed group. Folding "open before closed"
        // into the same comparator as a primary key, with the chosen sort
        // option as the tiebreaker, keeps both intact at once.
        int sortByOption(Venue a, Venue b) {
          switch (filters.sortOption) {
            case VenueSortOption.ratingHighToLow:
              return b.ratingAvg.compareTo(a.ratingAvg);
            case VenueSortOption.priceLowToHigh:
              return _compareCost(
                a.costPerCustomer,
                b.costPerCustomer,
                ascending: true,
              );
            case VenueSortOption.priceHighToLow:
              return _compareCost(
                a.costPerCustomer,
                b.costPerCustomer,
                ascending: false,
              );
            case VenueSortOption.recommended:
              return 0;
          }
        }

        items.sort((a, b) {
          if (a.venue.isOpen != b.venue.isOpen) {
            return a.venue.isOpen ? -1 : 1;
          }
          return sortByOption(a.venue, b.venue);
        });
        return items;
      });
    });
