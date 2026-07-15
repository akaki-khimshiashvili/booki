// lib/features/venues/presentation/screens/category_venues_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_provider.dart';
import '../providers/venue_filter_provider.dart';
import '../providers/filter_options_provider.dart';
import '../widgets/venue_card.dart';
import '../widgets/venue_card_skeleton.dart';
import '../widgets/venue_search_bar.dart';
import '../widgets/restaurant_filter_sheet.dart';
import '../widgets/gaming_hub_filter_sheet.dart';
import 'venue_detail_screen.dart';
import 'category_home_screen.dart';

class CategoryVenuesScreen extends ConsumerWidget {
  final CategoryDefinition category;

  const CategoryVenuesScreen({super.key, required this.category});

  bool get _isGamingHub => category.categoryKeys.contains('gaming_hub');

  void _openFilterSheet(
    BuildContext context,
    WidgetRef ref, {
    required List<String> availableCuisines,
    required List<({String id, String name})> districts,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _isGamingHub
          ? GamingHubFilterSheet(
              categoryKey: category.title,
              districts: districts,
            )
          : RestaurantFilterSheet(
              categoryKey: category.title,
              availableCuisines: availableCuisines,
              districts: districts,
            ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryKey = category.title;
    final venuesAsync = ref.watch(venuesProvider);
    final filteredAsync = ref.watch(
      filteredVenuesProvider(
        FilteredVenuesArgs(
          categoryKey: categoryKey,
          categories: category.categoryKeys,
        ),
      ),
    );
    final filters = ref.watch(venueFilterProvider(categoryKey));
    final filterController = ref.read(
      venueFilterProvider(categoryKey).notifier,
    );

    final cuisinesAsync = ref.watch(allCuisinesProvider);
    final districtsAsync = ref.watch(districtsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(category.title)),
      body: Column(
        children: [
          VenueSearchBar(
            initialValue: filters.searchQuery,
            onChanged: filterController.setSearchQuery,
            onFilterTap: () {
              final cuisines = cuisinesAsync.maybeWhen(
                data: (c) => c,
                orElse: () => <String>[],
              );
              final districts = districtsAsync.maybeWhen(
                data: (d) => d,
                orElse: () => <({String id, String name})>[],
              );
              _openFilterSheet(
                context,
                ref,
                availableCuisines: cuisines,
                districts: districts,
              );
            },
            activeFilterCount: filters.activeCount,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(venuesProvider),
              child: filteredAsync.when(
                data: (venues) {
                  if (venues.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: Center(
                            child: Text('No venues match your filters'),
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: venues.length,
                    itemBuilder: (context, index) {
                      final venue = venues[index];
                      return VenueCard(
                        venue: venue,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  VenueDetailScreen(venueId: venue.id),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
                loading: () => const VenueListSkeleton(),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 80),
                      child: Center(child: Text('Failed to load venues: $err')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
