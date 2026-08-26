// lib/features/venues/presentation/widgets/randomizer_sheet.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import '../providers/venue_provider.dart';
import '../providers/filter_options_provider.dart';
import '../providers/randomizer_provider.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens the "Randomizer" popup. This doesn't pick anything itself — it
/// just collects what to ask BookiAI for (a whole venue, scoped by cuisine
/// and/or district; or food at a venue the diner already picked) and
/// resolves to that request as a plain sentence, ready to hand straight to
/// the AI chat pipeline. Null if the diner closed it without asking
/// anything.
Future<String?> showRandomizerSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const RandomizerSheet(),
  );
}

class RandomizerSheet extends ConsumerStatefulWidget {
  const RandomizerSheet({super.key});

  @override
  ConsumerState<RandomizerSheet> createState() => _RandomizerSheetState();
}

class _RandomizerSheetState extends ConsumerState<RandomizerSheet> {
  RandomizerMode _mode = RandomizerMode.venue;
  Venue? _foodVenue;

  void _submitVenueRequest(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final criteria = ref.read(randomizerCriteriaProvider);
    final interests =
        ref.read(userProfileProvider).valueOrNull?.cuisineInterests ??
        const <String>[];
    final districts = ref.read(districtsProvider).valueOrNull ?? const [];
    final districtNamesById = {for (final d in districts) d.id: d.name};

    HapticsService.tap();
    Navigator.of(context).pop(
      _buildVenuePrompt(
        l10n: l10n,
        criteria: criteria,
        interests: interests,
        districtNamesById: districtNamesById,
      ),
    );
  }

  void _submitFoodRequest(BuildContext context, Venue venue) {
    final l10n = AppLocalizations.of(context)!;
    HapticsService.tap();
    Navigator.of(context).pop(l10n.randomizerPromptFoodAtVenue(venue.title));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Icon(
                  Icons.casino_outlined,
                  color: theme.colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.randomizerSheetTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                PressFeedback(
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  ),
                ),
              ],
            ),
            Text(
              l10n.randomizerSheetSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            // The app's own sliding-capsule segmented control (same spring
            // physics as the filter sheet's Cuisine/District switcher and
            // Settings' theme picker) in place of the stock Material
            // SegmentedButton, so every either/or choice in the app moves
            // the same way (apple-design §16 — familiarity/consistency).
            PillTabBar(
              labels: [l10n.randomizerModeVenue, l10n.randomizerModeFood],
              activeIndex: _mode == RandomizerMode.venue ? 0 : 1,
              onChanged: (i) {
                HapticsService.tap();
                setState(
                  () => _mode = i == 0
                      ? RandomizerMode.venue
                      : RandomizerMode.food,
                );
              },
            ),
            const SizedBox(height: 20),
            // Cross-fades + settles in from a touch below, instead of the
            // Venue/Food content teleporting the instant the pill above
            // moves (animate skill — "preventing a jarring change").
            // Transform + opacity only, ease-out, well under 300ms; skips
            // straight to the end state under reduced motion.
            AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position:
                      Tween<Offset>(
                        begin: const Offset(0, 0.03),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOut,
                        ),
                      ),
                  child: child,
                ),
              ),
              child: _mode == RandomizerMode.venue
                  ? KeyedSubtree(
                      key: const ValueKey('venue'),
                      child: _VenuePane(
                        onSubmit: () => _submitVenueRequest(context),
                      ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('food'),
                      child: _FoodPane(
                        venue: _foodVenue,
                        onSetVenue: (v) => setState(() => _foodVenue = v),
                        onChangeVenue: () => setState(() => _foodVenue = null),
                        onSubmit: (v) => _submitFoodRequest(context, v),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Cuisine + district scoping for an AI-picked venue, then a single button
/// that hands the composed request off to BookiAI — no local picking, no
/// reveal, the AI does the actual choosing (venue and what to eat there).
class _VenuePane extends StatelessWidget {
  final VoidCallback onSubmit;

  const _VenuePane({required this.onSubmit});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _InfoBanner(text: l10n.randomizerVenueModeInfo),
        const SizedBox(height: 20),
        const _CuisineSection(),
        const SizedBox(height: 20),
        const _DistrictSection(),
        const SizedBox(height: 24),
        _RandomizeButton(
          label: l10n.randomizerRandomizeButton,
          onSubmit: onSubmit,
        ),
      ],
    );
  }
}

/// Food mode has a hard precondition: a venue. Until one's picked, the
/// only available action is picking it (by search) — once it's set, the
/// only next action is asking BookiAI what to eat there.
class _FoodPane extends StatelessWidget {
  final Venue? venue;
  final ValueChanged<Venue> onSetVenue;
  final VoidCallback onChangeVenue;
  final ValueChanged<Venue> onSubmit;

  const _FoodPane({
    required this.venue,
    required this.onSetVenue,
    required this.onChangeVenue,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final selected = venue;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeOut,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.03),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
          child: child,
        ),
      ),
      child: selected == null
          ? Column(
              key: const ValueKey('search'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.randomizerFoodPickVenueHint,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _SearchPane(onPick: onSetVenue),
              ],
            )
          : Column(
              key: const ValueKey('selected'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SelectedVenueHeader(venue: selected, onChange: onChangeVenue),
                const SizedBox(height: 20),
                _RandomizeButton(
                  label: l10n.randomizerRandomizeButton,
                  onSubmit: () => onSubmit(selected),
                ),
              ],
            ),
    );
  }
}

/// The "Randomize" CTA — the one climactic action this whole sheet leads
/// to. Rare and deliberate (once per randomizer visit, not a control
/// touched tens of times a day), so it earns the delight budget the
/// animate skill reserves for that tier: the icon takes one full turn —
/// literally rolling the dice — before the sheet hands off to BookiAI,
/// instead of dismissing the instant it's tapped. `_submitting` blocks a
/// second tap mid-roll; reduced motion skips the flourish and submits
/// immediately.
class _RandomizeButton extends StatefulWidget {
  final String label;
  final VoidCallback onSubmit;

  const _RandomizeButton({required this.label, required this.onSubmit});

  @override
  State<_RandomizeButton> createState() => _RandomizeButtonState();
}

class _RandomizeButtonState extends State<_RandomizeButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  bool _submitting = false;

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (_submitting) return;
    HapticsService.tap();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      widget.onSubmit();
      return;
    }
    setState(() => _submitting = true);
    await _spinController.forward(from: 0);
    if (!mounted) return;
    widget.onSubmit();
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _submitting ? null : _handleTap,
      style: FilledButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _spinController,
            builder: (context, child) {
              // Rotation on screen reads best eased in and out, not linear
              // (animate skill's easing table — "moving/morphing" → ease-in-out).
              final t = Curves.easeInOut.transform(_spinController.value);
              return Transform.rotate(angle: t * 2 * math.pi, child: child);
            },
            child: const Icon(Icons.auto_awesome),
          ),
          const SizedBox(width: 8),
          Text(widget.label),
        ],
      ),
    );
  }
}

/// Clarifies what "randomize" actually means before the diner touches any
/// filter — that leaving everything blank hands both the venue and the
/// food choice to BookiAI, and that a venue-specific food roll lives on
/// the Food tab instead.
class _InfoBanner extends StatelessWidget {
  final String text;

  const _InfoBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedVenueHeader extends StatelessWidget {
  final Venue venue;
  final VoidCallback onChange;

  const _SelectedVenueHeader({required this.venue, required this.onChange});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, size: 18, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              venue.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          PressFeedback(
            child: TextButton(
              onPressed: onChange,
              child: Text(l10n.randomizerChangeVenueButton),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three mutually-exclusive cuisine scopes; picking "Choose cuisines"
/// reveals a multi-select chip list underneath (one or many at once).
class _CuisineSection extends ConsumerWidget {
  const _CuisineSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final criteria = ref.watch(randomizerCriteriaProvider);
    final controller = ref.read(randomizerCriteriaProvider.notifier);
    final interests =
        ref.watch(userProfileProvider).valueOrNull?.cuisineInterests ??
        const <String>[];
    final cuisines = ref.watch(allCuisinesProvider).valueOrNull ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.randomizerCuisineSectionLabel,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterOptionChip(
              icon: Icons.favorite_rounded,
              label: l10n.randomizerCuisineMyInterests,
              selected: criteria.cuisineScope == CuisineScope.myInterests,
              onTap: () => controller.setCuisineScope(CuisineScope.myInterests),
            ),
            FilterOptionChip(
              icon: Icons.shuffle_rounded,
              label: l10n.randomizerCuisineOther,
              selected: criteria.cuisineScope == CuisineScope.other,
              onTap: () => controller.setCuisineScope(CuisineScope.other),
            ),
            FilterOptionChip(
              icon: Icons.tune_rounded,
              label: l10n.randomizerCuisineSelect,
              selected: criteria.cuisineScope == CuisineScope.selectCuisines,
              onTap: () =>
                  controller.setCuisineScope(CuisineScope.selectCuisines),
            ),
          ],
        ),
        if (criteria.cuisineScope == CuisineScope.myInterests &&
            interests.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            l10n.randomizerNoInterestsHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (criteria.cuisineScope == CuisineScope.selectCuisines &&
            cuisines.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: cuisines.map((cuisine) {
              final selected = criteria.selectedCuisines.contains(cuisine);
              return FilterOptionChip(
                label: formatEnumLabel(cuisine),
                selected: selected,
                onTap: () => controller.toggleCuisine(cuisine),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

/// Multi-select district picker — "Anywhere" clears the set, any specific
/// district toggles independently, so one or several can be active at once.
class _DistrictSection extends ConsumerWidget {
  const _DistrictSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final criteria = ref.watch(randomizerCriteriaProvider);
    final controller = ref.read(randomizerCriteriaProvider.notifier);
    final districts = ref.watch(districtsProvider).valueOrNull ?? const [];

    if (districts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.randomizerDistrictLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterOptionChip(
              label: l10n.randomizerAnyDistrict,
              selected: criteria.districtIds.isEmpty,
              onTap: () => controller.clearDistricts(),
            ),
            ...districts.map((d) {
              final selected = criteria.districtIds.contains(d.id);
              return FilterOptionChip(
                label: d.name,
                selected: selected,
                onTap: () => controller.toggleDistrict(d.id),
              );
            }),
          ],
        ),
      ],
    );
  }
}

/// A plain name search with the venue photo shown right in the result
/// row, used by Food mode to pick which venue to ask BookiAI about.
class _SearchPane extends ConsumerStatefulWidget {
  final ValueChanged<Venue> onPick;

  const _SearchPane({required this.onPick});

  @override
  ConsumerState<_SearchPane> createState() => _SearchPaneState();
}

class _SearchPaneState extends ConsumerState<_SearchPane> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final venuesAsync = ref.watch(venuesProvider);
    final allVenues = venuesAsync.valueOrNull ?? const <Venue>[];
    final pool = allVenues
        .where((v) => randomizableCategoryKeys.contains(v.primaryCategory))
        .toList();

    final query = _query.trim().toLowerCase();
    final results = query.isEmpty
        ? pool
        : pool.where((v) => v.title.toLowerCase().contains(query)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: l10n.randomizerSearchHint,
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        if (venuesAsync.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (results.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                l10n.randomizerSearchEmptyMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          for (final venue in results)
            _SearchResultTile(venue: venue, onTap: () => widget.onPick(venue)),
      ],
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final Venue venue;
  final VoidCallback onTap;

  const _SearchResultTile({required this.venue, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return PressFeedback(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: venue.coverImageUrl != null
                        ? Image.network(
                            venue.coverImageUrl!,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return AppShimmer(
                                child: Container(
                                  color: colorScheme.surfaceContainerHigh,
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) =>
                                Container(
                                  color: colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.storefront_outlined,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                          )
                        : Container(
                            color: colorScheme.surfaceContainerHigh,
                            child: Icon(
                              Icons.storefront_outlined,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        venue.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (venue.cuisines.isNotEmpty ||
                          venue.districtName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (venue.cuisines.isNotEmpty)
                              venue.cuisines
                                  .take(2)
                                  .map(formatEnumLabel)
                                  .join(' · '),
                            if (venue.districtName != null) venue.districtName!,
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colorScheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Composes the free-text request sent to BookiAI for Venue mode — reads
/// as something a diner might actually type, since it's both shown as
/// their own chat bubble and what the AI parses for cuisine/district
/// filters (see the ai-chat function's own extraction step).
String _buildVenuePrompt({
  required AppLocalizations l10n,
  required RandomizerCriteria criteria,
  required List<String> interests,
  required Map<String, String> districtNamesById,
}) {
  final clauses = <String>[l10n.randomizerPromptVenueBase];

  switch (criteria.cuisineScope) {
    case CuisineScope.myInterests:
      if (interests.isNotEmpty) {
        clauses.add(l10n.randomizerPromptCuisineInterests);
      }
      break;
    case CuisineScope.other:
      clauses.add(l10n.randomizerPromptCuisineOther);
      break;
    case CuisineScope.selectCuisines:
      if (criteria.selectedCuisines.isNotEmpty) {
        final names = criteria.selectedCuisines.map(formatEnumLabel).join(', ');
        clauses.add(l10n.randomizerPromptCuisineSelected(names));
      }
      break;
  }

  if (criteria.districtIds.isNotEmpty) {
    final names = criteria.districtIds
        .map((id) => districtNamesById[id])
        .whereType<String>()
        .join(' ${l10n.randomizerPromptJoinOr} ');
    if (names.isNotEmpty) {
      clauses.add(l10n.randomizerPromptDistricts(names));
    }
  }

  return '${clauses.join(' ')}. ${l10n.randomizerPromptVenueFoodSuffix}';
}
