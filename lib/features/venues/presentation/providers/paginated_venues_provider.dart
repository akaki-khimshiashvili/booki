// lib/features/venues/presentation/providers/paginated_venues_provider.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import 'venue_provider.dart';
import 'venue_filter_provider.dart';
import '../../../../core/providers/locale_provider.dart';

const _pageSize = 20;

class VenuesPageState {
  final List<Venue> venues;
  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;

  const VenuesPageState({
    this.venues = const [],
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  VenuesPageState copyWith({
    List<Venue>? venues,
    bool? isLoadingMore,
    bool? hasMore,
    Object? error,
  }) {
    return VenuesPageState(
      venues: venues ?? this.venues,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: error,
    );
  }
}

class VenueListArgs {
  final String categoryKey;
  final List<String> categoryKeys;

  const VenueListArgs({required this.categoryKey, required this.categoryKeys});

  @override
  bool operator ==(Object other) =>
      other is VenueListArgs &&
      other.categoryKey == categoryKey &&
      other.categoryKeys.length == categoryKeys.length &&
      other.categoryKeys.every(categoryKeys.contains);

  @override
  int get hashCode => Object.hash(categoryKey, Object.hashAll(categoryKeys));
}

final paginatedVenuesProvider = StateNotifierProvider.family
    .autoDispose<PaginatedVenuesController, VenuesPageState, VenueListArgs>((
      ref,
      args,
    ) {
      final controller = PaginatedVenuesController(ref, args);
      controller.loadFirstPage();
      return controller;
    });

class PaginatedVenuesController extends StateNotifier<VenuesPageState> {
  PaginatedVenuesController(this._ref, this.args)
    : super(const VenuesPageState());

  final Ref _ref;
  final VenueListArgs args;
  int _offset = 0;
  bool _isFetching = false;

  Future<void> loadFirstPage() async {
    _offset = 0;
    _isFetching = true;
    state = const VenuesPageState(isLoadingMore: true);
    await _fetchPage(reset: true);
  }

  Future<void> loadNextPage() async {
    if (_isFetching || !state.hasMore) return;
    _isFetching = true;
    state = state.copyWith(isLoadingMore: true);
    await _fetchPage(reset: false);
  }

  Future<void> _fetchPage({required bool reset}) async {
    try {
      final repo = _ref.read(venueRepositoryProvider);
      final locale = _ref.read(localeControllerProvider) ?? const Locale('en');
      final filters = _ref.read(venueFilterProvider(args.categoryKey));

      final page = await repo.fetchVenuesPage(
        languageCode: locale.languageCode,
        categories: args.categoryKeys,
        search: filters.searchQuery.isEmpty ? null : filters.searchQuery,
        cuisines: filters.selectedCuisines.isEmpty
            ? null
            : filters.selectedCuisines.toList(),
        priceTiers: filters.selectedPriceTiers.isEmpty
            ? null
            : filters.selectedPriceTiers.toList(),
        districtId: filters.selectedDistrictId,
        minHourlyRate: filters.hourlyRateRange?.start,
        maxHourlyRate: filters.hourlyRateRange?.end,
        sort: switch (filters.sortOption) {
          VenueSortOption.ratingHighToLow => 'rating_desc',
          VenueSortOption.ratingLowToHigh => 'rating_asc',
          VenueSortOption.recommended => 'recommended',
        },
        limit: _pageSize,
        offset: _offset,
      );

      final combined = reset ? page : [...state.venues, ...page];
      _offset += page.length;

      state = state.copyWith(
        venues: combined,
        isLoadingMore: false,
        hasMore: page.length == _pageSize,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e);
    } finally {
      _isFetching = false;
    }
  }
}
