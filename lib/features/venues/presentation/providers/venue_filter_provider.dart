// lib/features/venues/presentation/providers/venue_filter_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import 'venue_provider.dart';
import 'package:flutter/material.dart';

class VenueFilters {
  final String searchQuery;
  final Set<String> selectedCuisines;
  final Set<String> selectedPriceTiers;
  final String? selectedDistrictId;
  final RangeValues? hourlyRateRange;

  const VenueFilters({
    this.searchQuery = '',
    this.selectedCuisines = const {},
    this.selectedPriceTiers = const {},
    this.selectedDistrictId,
    this.hourlyRateRange,
  });

  VenueFilters copyWith({
    String? searchQuery,
    Set<String>? selectedCuisines,
    Set<String>? selectedPriceTiers,
    String? selectedDistrictId,
    bool clearDistrict = false,
    RangeValues? hourlyRateRange,
    bool clearHourlyRate = false,
  }) {
    return VenueFilters(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedCuisines: selectedCuisines ?? this.selectedCuisines,
      selectedPriceTiers: selectedPriceTiers ?? this.selectedPriceTiers,
      selectedDistrictId: clearDistrict
          ? null
          : (selectedDistrictId ?? this.selectedDistrictId),
      hourlyRateRange: clearHourlyRate
          ? null
          : (hourlyRateRange ?? this.hourlyRateRange),
    );
  }

  bool get isActive =>
      searchQuery.isNotEmpty ||
      selectedCuisines.isNotEmpty ||
      selectedPriceTiers.isNotEmpty ||
      selectedDistrictId != null ||
      hourlyRateRange != null;

  int get activeCount =>
      (searchQuery.isNotEmpty ? 1 : 0) +
      (selectedCuisines.isNotEmpty ? 1 : 0) +
      (selectedPriceTiers.isNotEmpty ? 1 : 0) +
      (selectedDistrictId != null ? 1 : 0) +
      (hourlyRateRange != null ? 1 : 0);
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

  void setDistrict(String? districtId) {
    state = districtId == null
        ? state.copyWith(clearDistrict: true)
        : state.copyWith(selectedDistrictId: districtId);
  }

  void setHourlyRateRange(RangeValues? range) {
    state = range == null
        ? state.copyWith(clearHourlyRate: true)
        : state.copyWith(hourlyRateRange: range);
  }

  void reset() => state = const VenueFilters();
}

// Applies filters + category scoping to the full venue list
final filteredVenuesProvider = Provider.family
    .autoDispose<
      AsyncValue<List<Venue>>,
      ({String categoryKey, List<String> categories})
    >((ref, args) {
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

        if (filters.selectedDistrictId != null) {
          result = result
              .where((v) => v.districtId == filters.selectedDistrictId)
              .toList();
        }

        if (filters.hourlyRateRange != null) {
          result = result.where((v) {
            if (v.hourlyRate == null) return false;
            return v.hourlyRate! >= filters.hourlyRateRange!.start &&
                v.hourlyRate! <= filters.hourlyRateRange!.end;
          }).toList();
        }

        return result;
      });
    });
