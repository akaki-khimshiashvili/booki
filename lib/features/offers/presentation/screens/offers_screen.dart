// lib/features/offers/presentation/screens/offers_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/user_location_provider.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../providers/offer_filter_provider.dart';
import '../providers/offer_provider.dart';
import '../widgets/offer_card.dart';
import '../widgets/offer_detail_dialog.dart';
import '../widgets/offer_search_bar.dart';
import '../../../../core/widgets/load_error_view.dart';

class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  Future<void> _onQuickFilterTap(
    BuildContext context,
    WidgetRef ref,
    OfferQuickFilter filter,
  ) async {
    final controller = ref.read(offerFilterProvider.notifier);
    final isActive = ref.read(offerFilterProvider).quickFilter == filter;

    // Turning a filter off (or switching to any filter other than "Near
    // me") never needs location, so it can toggle immediately.
    if (isActive || filter != OfferQuickFilter.nearMe) {
      controller.toggleQuickFilter(filter);
      return;
    }

    // Turning "Near me" on: resolve the device location *before* marking
    // the chip selected, so a denied/unavailable permission never leaves
    // the chip looking active while silently sorting nothing (apple-design
    // §1 — feedback must reflect what's actually happening).
    final position = await ref.read(userPositionProvider.future);
    if (!context.mounted) return;
    if (position == null) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.offersLocationUnavailable)));
      return;
    }
    controller.toggleQuickFilter(filter);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final filteredAsync = ref.watch(filteredOffersProvider);
    final filters = ref.watch(offerFilterProvider);
    final filterController = ref.read(offerFilterProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.offersTitle)),
      body: Column(
        children: [
          OfferSearchBar(
            initialValue: filters.searchQuery,
            onChanged: filterController.setSearchQuery,
          ),
          _QuickFilterRow(
            l10n: l10n,
            activeFilter: filters.quickFilter,
            onTap: (filter) => _onQuickFilterTap(context, ref, filter),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(offersProvider),
              child: filteredAsync.when(
                data: (items) {
                  if (items.isEmpty) {
                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 80),
                          child: Center(child: Text(l10n.offersEmptyResults)),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      bottom: AppBottomNav.reservedHeight(context),
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return OfferCard(
                        item: item,
                        // A centered popup "window", not a bottom sheet —
                        // it opens showing just the headline, restaurant,
                        // and how long the offer still runs, then expands
                        // in place to the full start/end window and
                        // description on a second tap.
                        onTap: () =>
                            OfferDetailDialog.show(context, item.offer),
                      );
                    },
                  );
                },
                loading: () => const _OfferListSkeleton(),
                error: (err, _) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: LoadErrorView(
                        error: err,
                        onRetry: () => ref.invalidate(offersProvider),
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

/// The Offers tab's filter row: one chip per quick filter, single-select
/// (tapping the active one clears it) — same [FilterOptionChip] language
/// as the venue list's own quick filters, so the two screens read as one
/// consistent filtering vocabulary.
class _QuickFilterRow extends StatelessWidget {
  final AppLocalizations l10n;
  final OfferQuickFilter? activeFilter;
  final ValueChanged<OfferQuickFilter> onTap;

  const _QuickFilterRow({
    required this.l10n,
    required this.activeFilter,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Sized by its chips rather than a fixed height: Georgian script
    // stands taller than Latin, and a fixed-height row clipped it.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          FilterOptionChip(
            label: l10n.offersFilterNearMe,
            icon: Icons.near_me_rounded,
            selected: activeFilter == OfferQuickFilter.nearMe,
            onTap: () => onTap(OfferQuickFilter.nearMe),
          ),
          const SizedBox(width: 8),
          FilterOptionChip(
            label: l10n.offersFilterEndingSoon,
            icon: Icons.schedule_rounded,
            iconColor: const Color(0xFFE85D5D),
            selected: activeFilter == OfferQuickFilter.endingSoon,
            onTap: () => onTap(OfferQuickFilter.endingSoon),
          ),
          const SizedBox(width: 8),
          FilterOptionChip(
            label: l10n.offersFilterNew,
            icon: Icons.auto_awesome_rounded,
            iconColor: const Color(0xFF34D399),
            selected: activeFilter == OfferQuickFilter.newest,
            onTap: () => onTap(OfferQuickFilter.newest),
          ),
          const SizedBox(width: 8),
          FilterOptionChip(
            label: l10n.offersFilterTopRated,
            icon: Icons.star_rounded,
            iconColor: Colors.amber,
            selected: activeFilter == OfferQuickFilter.topRated,
            onTap: () => onTap(OfferQuickFilter.topRated),
          ),
        ],
      ),
    );
  }
}

class _OfferListSkeleton extends StatelessWidget {
  const _OfferListSkeleton();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: 4,
      itemBuilder: (context, index) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: AppShimmer(
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(color: colorScheme.surfaceContainerHigh),
              ),
            ),
          ),
        );
      },
    );
  }
}
