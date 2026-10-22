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
    // The active chip moves to the front (see QuickFilterChipRow).
    QuickFilterChipItem item(
      OfferQuickFilter filter,
      String label,
      IconData icon, [
      Color? iconColor,
    ]) => QuickFilterChipItem(
      id: filter,
      selected: activeFilter == filter,
      chip: FilterOptionChip(
        label: label,
        icon: icon,
        iconColor: iconColor,
        selected: activeFilter == filter,
        onTap: () => onTap(filter),
      ),
    );

    return QuickFilterChipRow(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      items: [
        item(
          OfferQuickFilter.nearMe,
          l10n.offersFilterNearMe,
          Icons.near_me_rounded,
        ),
        item(
          OfferQuickFilter.endingSoon,
          l10n.offersFilterEndingSoon,
          Icons.schedule_rounded,
          const Color(0xFFE85D5D),
        ),
        item(
          OfferQuickFilter.newest,
          l10n.offersFilterNew,
          Icons.auto_awesome_rounded,
          const Color(0xFF34D399),
        ),
        item(
          OfferQuickFilter.topRated,
          l10n.offersFilterTopRated,
          Icons.star_rounded,
          Colors.amber,
        ),
      ],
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
