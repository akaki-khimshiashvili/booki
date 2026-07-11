// lib/features/venues/presentation/screens/category_venues_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/paginated_venues_provider.dart';
import '../providers/venue_filter_provider.dart';
import '../providers/filter_options_provider.dart';
import '../widgets/venue_card.dart';
import '../widgets/venue_search_bar.dart';
import '../widgets/restaurant_filter_sheet.dart';
import '../widgets/gaming_hub_filter_sheet.dart';
import 'venue_detail_screen.dart';
import 'category_home_screen.dart';

class CategoryVenuesScreen extends ConsumerStatefulWidget {
  final CategoryDefinition category;

  const CategoryVenuesScreen({super.key, required this.category});

  @override
  ConsumerState<CategoryVenuesScreen> createState() =>
      _CategoryVenuesScreenState();
}

class _CategoryVenuesScreenState extends ConsumerState<CategoryVenuesScreen> {
  final _scrollController = ScrollController();

  bool get _isGamingHub => widget.category.categoryKeys.contains('gaming_hub');

  VenueListArgs get _args => VenueListArgs(
    categoryKey: widget.category.title,
    categoryKeys: widget.category.categoryKeys,
  );

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 300) {
      ref.read(paginatedVenuesProvider(_args).notifier).loadNextPage();
    }
  }

  void _openFilterSheet({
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
              categoryKey: widget.category.title,
              districts: districts,
            )
          : RestaurantFilterSheet(
              categoryKey: widget.category.title,
              availableCuisines: availableCuisines,
              districts: districts,
            ),
    ).whenComplete(() {
      // Filters may have changed while the sheet was open — reload
      ref.read(paginatedVenuesProvider(_args).notifier).loadFirstPage();
    });
  }

  @override
  Widget build(BuildContext context) {
    final pageState = ref.watch(paginatedVenuesProvider(_args));
    final filters = ref.watch(venueFilterProvider(widget.category.title));
    final filterController = ref.read(
      venueFilterProvider(widget.category.title).notifier,
    );

    final cuisinesAsync = ref.watch(allCuisinesProvider);
    final districtsAsync = ref.watch(districtsProvider);

    // Reload the first page whenever search text changes (debounced by
    // the search bar's own onChanged, so this fires only on real changes)
    ref.listen(venueFilterProvider(widget.category.title), (previous, next) {
      if (previous?.searchQuery != next.searchQuery) {
        ref.read(paginatedVenuesProvider(_args).notifier).loadFirstPage();
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(widget.category.title)),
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
                availableCuisines: cuisines,
                districts: districts,
              );
            },
            activeFilterCount: filters.activeCount,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref
                  .read(paginatedVenuesProvider(_args).notifier)
                  .loadFirstPage(),
              child: _buildBody(pageState),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(VenuesPageState pageState) {
    if (pageState.venues.isEmpty && pageState.isLoadingMore) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pageState.error != null && pageState.venues.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Center(
              child: Text('Failed to load venues: ${pageState.error}'),
            ),
          ),
        ],
      );
    }

    if (pageState.venues.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(child: Text('No venues match your filters')),
          ),
        ],
      );
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: pageState.venues.length + (pageState.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= pageState.venues.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final venue = pageState.venues[index];
        return VenueCard(
          venue: venue,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => VenueDetailScreen(venueId: venue.id),
              ),
            );
          },
        );
      },
    );
  }
}
