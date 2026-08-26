// lib/features/venues/presentation/widgets/randomizer_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/venue_model.dart';
import '../providers/venue_provider.dart';
import '../providers/filter_options_provider.dart';
import '../providers/randomizer_provider.dart';
import '../../../settings/presentation/providers/profile_provider.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/services/haptics_service.dart';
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
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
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
            SegmentedButton<RandomizerMode>(
              segments: [
                ButtonSegment(
                  value: RandomizerMode.venue,
                  label: Text(l10n.randomizerModeVenue),
                  icon: const Icon(Icons.storefront_outlined),
                ),
                ButtonSegment(
                  value: RandomizerMode.food,
                  label: Text(l10n.randomizerModeFood),
                  icon: const Icon(Icons.dinner_dining_outlined),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) =>
                  setState(() => _mode = selection.first),
            ),
            const SizedBox(height: 20),
            if (_mode == RandomizerMode.venue)
              _VenuePane(onSubmit: () => _submitVenueRequest(context))
            else
              _FoodPane(
                venue: _foodVenue,
                onSetVenue: (v) => setState(() => _foodVenue = v),
                onChangeVenue: () => setState(() => _foodVenue = null),
                onSubmit: (v) => _submitFoodRequest(context, v),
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
        FilledButton.icon(
          onPressed: onSubmit,
          icon: const Icon(Icons.auto_awesome),
          label: Text(l10n.randomizerRandomizeButton),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
          ),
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

    if (selected == null) {
      return Column(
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
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SelectedVenueHeader(venue: selected, onChange: onChangeVenue),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => onSubmit(selected),
          icon: const Icon(Icons.auto_awesome),
          label: Text(l10n.randomizerRandomizeButton),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
          ),
        ),
      ],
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
          TextButton(
            onPressed: onChange,
            child: Text(l10n.randomizerChangeVenueButton),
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
            ChoiceChip(
              avatar: const Icon(Icons.favorite_rounded, size: 16),
              label: Text(l10n.randomizerCuisineMyInterests),
              selected: criteria.cuisineScope == CuisineScope.myInterests,
              onSelected: (_) =>
                  controller.setCuisineScope(CuisineScope.myInterests),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.shuffle_rounded, size: 16),
              label: Text(l10n.randomizerCuisineOther),
              selected: criteria.cuisineScope == CuisineScope.other,
              onSelected: (_) =>
                  controller.setCuisineScope(CuisineScope.other),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.tune_rounded, size: 16),
              label: Text(l10n.randomizerCuisineSelect),
              selected: criteria.cuisineScope == CuisineScope.selectCuisines,
              onSelected: (_) =>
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
              return FilterChip(
                label: Text(formatEnumLabel(cuisine)),
                selected: selected,
                onSelected: (_) => controller.toggleCuisine(cuisine),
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
            ChoiceChip(
              label: Text(l10n.randomizerAnyDistrict),
              selected: criteria.districtIds.isEmpty,
              onSelected: (_) => controller.clearDistricts(),
            ),
            ...districts.map((d) {
              final selected = criteria.districtIds.contains(d.id);
              return FilterChip(
                label: Text(d.name),
                selected: selected,
                onSelected: (_) => controller.toggleDistrict(d.id),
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
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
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

    return Material(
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
        final names = criteria.selectedCuisines
            .map(formatEnumLabel)
            .join(', ');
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
