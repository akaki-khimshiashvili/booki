// lib/features/favorites/presentation/screens/favorites_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../venues/data/venue_model.dart';
import '../../../venues/presentation/providers/venue_provider.dart';
import '../../../venues/presentation/screens/venue_detail_screen.dart';
import '../providers/favorites_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';
import '../widgets/favorite_venue_card.dart';
import '../../../../core/widgets/load_error_view.dart';

/// Saved venues — each shown as a [FavoriteVenueCard]: a themed cover photo
/// with a "Book a table" action fused to its bottom, so reserving a saved
/// place is one tap away. Closed venues sort to the end of the list so the
/// ones you can actually book right now surface first.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    // Favorites belong to an account: a guest sees what this tab is for
    // and how to get it, instead of an empty list with no way forward.
    if (!ref.watch(isSignedInProvider)) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.favoritesTitle)),
        body: Padding(
          padding: EdgeInsets.only(
            bottom: AppBottomNav.reservedHeight(context),
          ),
          child: const GuestAuthPrompt(reason: AuthPromptReason.favoritesTab),
        ),
      );
    }

    final venuesAsync = ref.watch(venuesProvider);
    final favoriteIdsAsync = ref.watch(favoriteIdsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.favoritesTitle)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(venuesProvider);
          await ref.read(favoriteIdsProvider.notifier).refresh();
        },
        child: switch ((venuesAsync, favoriteIdsAsync)) {
          (AsyncData(:final value), AsyncData(value: final favoriteIds)) =>
            _buildList(context, l10n, value, favoriteIds),
          (AsyncError(:final error), _) => _ErrorState(error: error),
          (_, AsyncError(:final error)) => _ErrorState(error: error),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    AppLocalizations l10n,
    List<Venue> venues,
    Set<String> favoriteIds,
  ) {
    final favorites = venues.where((v) => favoriteIds.contains(v.id)).toList()
      // Open venues first — a saved place you can't currently book shouldn't
      // compete for the top of the list with ones you can.
      ..sort((a, b) {
        if (a.isOpen == b.isOpen) return 0;
        return a.isOpen ? -1 : 1;
      });

    if (favorites.isEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: _EmptyState(l10n: l10n),
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        0,
        16,
        0,
        16 + AppBottomNav.reservedHeight(context),
      ),
      itemCount: favorites.length,
      itemBuilder: (context, index) {
        final venue = favorites[index];
        return FavoriteVenueCard(
          venue: venue,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => VenueDetailScreen(venueId: venue.id),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final AppLocalizations l10n;

  const _EmptyState({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_border,
              size: 40,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.favoritesEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.favoritesEmptyMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final Object error;

  const _ErrorState({required this.error});

  @override
  Widget build(BuildContext context) {
    return LoadErrorView(error: error);
  }
}
