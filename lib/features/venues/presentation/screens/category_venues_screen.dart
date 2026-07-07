// lib/features/venues/presentation/screens/category_venues_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_provider.dart';
import '../widgets/venue_card.dart';
import 'venue_detail_screen.dart';
import 'category_home_screen.dart';

class CategoryVenuesScreen extends ConsumerWidget {
  final CategoryDefinition category;

  const CategoryVenuesScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venuesAsync = ref.watch(venuesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(category.title)),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(venuesProvider),
        child: venuesAsync.when(
          data: (allVenues) {
            final filtered = allVenues
                .where((v) => category.categoryKeys.contains(v.primaryCategory))
                .toList();

            if (filtered.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(
                      child: Text('No venues in this category yet'),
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
                        builder: (_) => VenueDetailScreen(venueId: venue.id),
                      ),
                    );
                  },
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Failed to load venues: $err')),
        ),
      ),
    );
  }
}
