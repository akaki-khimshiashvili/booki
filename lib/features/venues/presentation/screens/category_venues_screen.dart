// lib/features/venues/presentation/screens/category_venues_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_provider.dart';
import '../providers/venue_filter_provider.dart';
import '../providers/filter_options_provider.dart';
import '../../../../core/utils/cuisine_visuals.dart';
import '../../../../core/utils/cuisine_labels.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../widgets/venue_card.dart';
import '../widgets/venue_card_skeleton.dart';
import '../widgets/venue_search_bar.dart';
import '../widgets/restaurant_filter_sheet.dart';
import '../widgets/gaming_hub_filter_sheet.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'venue_detail_screen.dart';
import 'category_home_screen.dart';
import '../../../../core/widgets/load_error_view.dart';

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
    final l10n = AppLocalizations.of(context)!;
    final categoryKey = category.title;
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
    final cuisines = cuisinesAsync.maybeWhen(
      data: (c) => c,
      orElse: () => <String>[],
    );

    return Scaffold(
      appBar: AppBar(
        // Shrinks to fit rather than cutting off: the Georgian title is
        // long for a small phone's top bar.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(category.label(AppLocalizations.of(context)!)),
        ),
      ),
      body: Column(
        children: [
          VenueSearchBar(
            initialValue: filters.searchQuery,
            onChanged: filterController.setSearchQuery,
            onFilterTap: () {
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
          // Common path first (apple-design §16 — simplicity): the sort
          // toggle and cuisine picks most venue-browsing sessions actually
          // reach for, one tap away instead of buried behind the full
          // filter sheet. Everything else (price tier, district, other
          // sort options) stays one level deeper in that sheet. Gaming
          // Hub has no cuisines to offer here, so it skips this row.
          if (!_isGamingHub && cuisines.isNotEmpty)
            _QuickFilterRow(
              l10n: l10n,
              filters: filters,
              cuisines: cuisines,
              controller: filterController,
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(venuesProvider),
              child: filteredAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 80),
                          child: Center(child: Text(l10n.venueEmptyResults)),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final venue = item.venue;
                      // Tapping a card that matched via a dish (not just
                      // its title) goes straight to that venue's Menu tab
                      // with the same search already typed into it — the
                      // whole reason this card was in these results, one
                      // tap deep, instead of landing on the Overview tab
                      // and making the diner search the menu all over
                      // again for something they already found once.
                      final matchedByDish = item.matchedDishes.isNotEmpty;
                      return VenueCard(
                        venue: venue,
                        matchedDishes: item.matchedDishes,
                        matchedQuery: item.matchedQuery,
                        onTap: () {
                          // Only taps from this list count towards the
                          // venue's listing-click metrics -- not the AI
                          // chat or the home screen tiles.
                          ref
                              .read(venueRepositoryProvider)
                              .logListingClick(venue.id);
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => VenueDetailScreen(
                                venueId: venue.id,
                                initialMenuSearch: matchedByDish
                                    ? filters.searchQuery
                                    : null,
                              ),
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
                      padding: const EdgeInsets.only(top: 40),
                      child: LoadErrorView(
                        error: err,
                        onRetry: () => ref.invalidate(venuesProvider),
                      ),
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

/// A single-line, horizontally scrolling row of the venue list's
/// highest-value filters — reuses the exact [FilterOptionChip]/glass
/// language from the full filter sheet, so a chip picked here and one
/// picked in the sheet are visually and behaviorally the same control,
/// not two different-looking pickers for the same state.
class _QuickFilterRow extends StatelessWidget {
  final AppLocalizations l10n;
  final VenueFilters filters;
  final List<String> cuisines;
  final VenueFilterController controller;

  const _QuickFilterRow({
    required this.l10n,
    required this.filters,
    required this.cuisines,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final topRated = filters.sortOption == VenueSortOption.ratingHighToLow;

    // Sized by its chips rather than a fixed height: Georgian script
    // stands taller than Latin, and a fixed-height row clipped it.
    // Picked chips move to the front (see QuickFilterChipRow).
    return QuickFilterChipRow(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      items: [
        QuickFilterChipItem(
          id: 'top_rated',
          selected: topRated,
          chip: FilterOptionChip(
            label: l10n.quickFilterTopRated,
            icon: Icons.star_rounded,
            iconColor: Colors.amber,
            selected: topRated,
            onTap: () => controller.setSortOption(
              topRated
                  ? VenueSortOption.recommended
                  : VenueSortOption.ratingHighToLow,
            ),
          ),
        ),
        for (final cuisine in cuisines)
          QuickFilterChipItem(
            id: cuisine,
            selected: filters.selectedCuisines.contains(cuisine),
            chip: FilterOptionChip(
              label: cuisineLabel(AppLocalizations.of(context)!, cuisine),
              icon: cuisineVisualFor(cuisine).icon,
              iconColor: cuisineVisualFor(cuisine).tint,
              selected: filters.selectedCuisines.contains(cuisine),
              onTap: () => controller.toggleCuisine(cuisine),
            ),
          ),
      ],
    );
  }
}
