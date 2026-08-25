// lib/features/venues/presentation/providers/venue_filter_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import 'venue_provider.dart';
import 'package:flutter/material.dart';

enum VenueSortOption {
  recommended,
  ratingHighToLow,
  priceLowToHigh,
  priceHighToLow,
}

// Ordinal used to sort by price tier — nulls (no tier set) always sort
// last, in either direction, rather than clumping at the front on a
// low-to-high sort.
const _priceTierOrder = {'budget': 1, 'moderate': 2, 'upscale': 3, 'luxury': 4};

int _comparePriceTier(String? a, String? b, {required bool ascending}) {
  final orderA = _priceTierOrder[a];
  final orderB = _priceTierOrder[b];
  if (orderA == null && orderB == null) return 0;
  if (orderA == null) return 1;
  if (orderB == null) return -1;
  return ascending ? orderA.compareTo(orderB) : orderB.compareTo(orderA);
}

class VenueFilters {
  final String searchQuery;
  final Set<String> selectedCuisines;
  final Set<String> selectedPriceTiers;
  final Set<String> selectedDistrictIds;
  final RangeValues? hourlyRateRange;
  final VenueSortOption sortOption;

  const VenueFilters({
    this.searchQuery = '',
    this.selectedCuisines = const {},
    this.selectedPriceTiers = const {},
    this.selectedDistrictIds = const {},
    this.hourlyRateRange,
    this.sortOption = VenueSortOption.recommended,
  });

  VenueFilters copyWith({
    String? searchQuery,
    Set<String>? selectedCuisines,
    Set<String>? selectedPriceTiers,
    Set<String>? selectedDistrictIds,
    RangeValues? hourlyRateRange,
    bool clearHourlyRate = false,
    VenueSortOption? sortOption,
  }) {
    return VenueFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCuisines: selectedCuisines ?? this.selectedCuisines,
      selectedPriceTiers: selectedPriceTiers ?? this.selectedPriceTiers,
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
      selectedPriceTiers.isNotEmpty ||
      selectedDistrictIds.isNotEmpty ||
      hourlyRateRange != null ||
      sortOption != VenueSortOption.recommended;

  int get activeCount =>
      (searchQuery.isNotEmpty ? 1 : 0) +
      (selectedCuisines.isNotEmpty ? 1 : 0) +
      (selectedPriceTiers.isNotEmpty ? 1 : 0) +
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

  void togglePriceTier(String tier) {
    final updated = Set<String>.from(state.selectedPriceTiers);
    updated.contains(tier) ? updated.remove(tier) : updated.add(tier);
    state = state.copyWith(selectedPriceTiers: updated);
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

// Applies filters + category scoping to the full venue list
final filteredVenuesProvider = Provider.family
    .autoDispose<AsyncValue<List<Venue>>, FilteredVenuesArgs>((ref, args) {
      final venuesAsync = ref.watch(venuesProvider);
      final filters = ref.watch(venueFilterProvider(args.categoryKey));

      return venuesAsync.whenData((allVenues) {
        var result = allVenues
            .where((v) => args.categories.contains(v.primaryCategory))
            .toList();

        if (filters.searchQuery.isNotEmpty) {
          final query = filters.searchQuery.toLowerCase();
          result = result
              .where((v) => v.title.toLowerCase().contains(query))
              .toList();
        }

        if (filters.selectedCuisines.isNotEmpty) {
          result = result
              .where((v) => v.cuisines.any(filters.selectedCuisines.contains))
              .toList();
        }

        if (filters.selectedPriceTiers.isNotEmpty) {
          result = result
              .where(
                (v) =>
                    v.priceTier != null &&
                    filters.selectedPriceTiers.contains(v.priceTier),
              )
              .toList();
        }

        if (filters.selectedDistrictIds.isNotEmpty) {
          result = result
              .where(
                (v) =>
                    v.districtId != null &&
                    filters.selectedDistrictIds.contains(v.districtId),
              )
              .toList();
        }

        if (filters.hourlyRateRange != null) {
          result = result.where((v) {
            if (v.hourlyRate == null) return false;
            return v.hourlyRate! >= filters.hourlyRateRange!.start &&
                v.hourlyRate! <= filters.hourlyRateRange!.end;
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
              return _comparePriceTier(
                a.priceTier,
                b.priceTier,
                ascending: true,
              );
            case VenueSortOption.priceHighToLow:
              return _comparePriceTier(
                a.priceTier,
                b.priceTier,
                ascending: false,
              );
            case VenueSortOption.recommended:
              return 0;
          }
        }

        result.sort((a, b) {
          if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
          return sortByOption(a, b);
        });
        return result;
      });
    });
