// lib/features/venues/presentation/screens/category_venues_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_provider.dart';
import '../providers/venue_filter_provider.dart';
import '../widgets/venue_card.dart';
import '../widgets/venue_search_bar.dart';
import '../widgets/restaurant_filter_sheet.dart';
import '../widgets/gaming_hub_filter_sheet.dart';
import 'venue_detail_screen.dart';
import 'category_home_screen.dart';

class CategoryVenuesScreen extends ConsumerWidget {
  final CategoryDefinition category;

  const CategoryVenuesScreen({super.key, required this.category});

  bool get _isGamingHub => category.categoryKeys.contains('gaming_hub');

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
    final controller = ref.read(venueFilterProvider(categoryKey).notifier);

    // Derive available cuisines/districts from the unfiltered category set,
    // so filter options don't shrink as filters get applied
    final categoryVenues = venuesAsync.maybeWhen(
      data: (all) => all
          .where((v) => category.categoryKeys.contains(v.primaryCategory))
          .toList(),
      orElse: () => [],
    );
    final List<String> availableCuisines =
        categoryVenues.expand<String>((v) => v.cuisines).toSet().toList()
          ..sort();
    final Map<String, String> districtMap = {
      for (final v in categoryVenues)
        if (v.districtId != null && v.districtName != null)
          v.districtId!: v.districtName!,
    };

    final List<({String id, String name})> districts = districtMap.entries
        .map((e) => (id: e.key, name: e.value))
        .toList();

    void openFilterSheet() {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _isGamingHub
            ? GamingHubFilterSheet(
                categoryKey: categoryKey,
                districts: districts,
              )
            : RestaurantFilterSheet(
                categoryKey: categoryKey,
                availableCuisines: availableCuisines,
                districts: districts,
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(category.title)),
      body: Column(
        children: [
          VenueSearchBar(
            initialValue: filters.searchQuery,
            onChanged: controller.setSearchQuery,
            onFilterTap: openFilterSheet,
            activeFilterCount: filters.activeCount,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(venuesProvider),
              child: filteredAsync.when(
                data: (filtered) {
                  if (filtered.isEmpty) {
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
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final venue = filtered[index];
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
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) =>
                    Center(child: Text('Failed to load venues: $err')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
