// lib/features/venues/presentation/widgets/restaurant_filter_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_filter_provider.dart';
import '../../../../core/utils/cuisine_visuals.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/press_feedback.dart';

const priceTierLabels = {
  'budget': '\$',
  'moderate': '\$\$',
  'upscale': '\$\$\$',
  'luxury': '\$\$\$\$',
};

class RestaurantFilterSheet extends ConsumerWidget {
  final String categoryKey;
  final List<String> availableCuisines;
  final List<({String id, String name})> districts;

  const RestaurantFilterSheet({
    super.key,
    required this.categoryKey,
    required this.availableCuisines,
    required this.districts,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(venueFilterProvider(categoryKey));
    final controller = ref.read(venueFilterProvider(categoryKey).notifier);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ListView(
            controller: scrollController,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filters', style: theme.textTheme.titleLarge),
                  PressFeedback(
                    child: TextButton(
                      onPressed: controller.reset,
                      child: const Text('Reset'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              _SectionLabel('Sort by'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterOptionChip(
                    label: 'Recommended',
                    selected: filters.sortOption == VenueSortOption.recommended,
                    onTap: () =>
                        controller.setSortOption(VenueSortOption.recommended),
                  ),
                  FilterOptionChip(
                    label: 'Highest rated',
                    selected:
                        filters.sortOption == VenueSortOption.ratingHighToLow,
                    onTap: () => controller.setSortOption(
                      VenueSortOption.ratingHighToLow,
                    ),
                  ),
                  FilterOptionChip(
                    label: 'Price: low to high',
                    selected:
                        filters.sortOption == VenueSortOption.priceLowToHigh,
                    onTap: () => controller.setSortOption(
                      VenueSortOption.priceLowToHigh,
                    ),
                  ),
                  FilterOptionChip(
                    label: 'Price: high to low',
                    selected:
                        filters.sortOption == VenueSortOption.priceHighToLow,
                    onTap: () => controller.setSortOption(
                      VenueSortOption.priceHighToLow,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),
              _SectionLabel('Price'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: priceTierLabels.entries.map((entry) {
                  final selected = filters.selectedPriceTiers.contains(
                    entry.key,
                  );
                  return FilterOptionChip(
                    label: entry.value,
                    selected: selected,
                    onTap: () => controller.togglePriceTier(entry.key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 28),
              _SectionLabel('Cuisine & district'),
              const SizedBox(height: 10),
              _CuisineDistrictPicker(
                categoryKey: categoryKey,
                availableCuisines: availableCuisines,
                districts: districts,
              ),

              const SizedBox(height: 28),
              PressFeedback(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Show results'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Cuisine and district share one picker: a pill tab bar switches which
/// dimension is being browsed, while anything already picked from either
/// one — across both tabs — surfaces as a removable chip above the
/// switcher, so switching tabs never hides an active filter.
class _CuisineDistrictPicker extends ConsumerStatefulWidget {
  final String categoryKey;
  final List<String> availableCuisines;
  final List<({String id, String name})> districts;

  const _CuisineDistrictPicker({
    required this.categoryKey,
    required this.availableCuisines,
    required this.districts,
  });

  @override
  ConsumerState<_CuisineDistrictPicker> createState() =>
      _CuisineDistrictPickerState();
}

class _CuisineDistrictPickerState
    extends ConsumerState<_CuisineDistrictPicker> {
  int _tab = 0; // 0 = cuisine, 1 = district

  @override
  Widget build(BuildContext context) {
    final filters = ref.watch(venueFilterProvider(widget.categoryKey));
    final controller = ref.read(
      venueFilterProvider(widget.categoryKey).notifier,
    );

    final selectedDistricts = widget.districts.where(
      (d) => filters.selectedDistrictIds.contains(d.id),
    );

    final hasSelections =
        filters.selectedCuisines.isNotEmpty ||
        filters.selectedDistrictIds.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasSelections) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cuisine in filters.selectedCuisines)
                RemovableFilterChip(
                  label: formatEnumLabel(cuisine),
                  icon: cuisineVisualFor(cuisine).icon,
                  onRemove: () => controller.toggleCuisine(cuisine),
                ),
              for (final d in selectedDistricts)
                RemovableFilterChip(
                  label: d.name,
                  onRemove: () => controller.toggleDistrict(d.id),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],

        PillTabBar(
          labels: const ['Cuisine', 'District'],
          activeIndex: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 14),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _tab == 0
              ? widget.availableCuisines.map((cuisine) {
                  final selected = filters.selectedCuisines.contains(cuisine);
                  final visual = cuisineVisualFor(cuisine);
                  return FilterOptionChip(
                    label: formatEnumLabel(cuisine),
                    selected: selected,
                    icon: visual.icon,
                    iconColor: visual.tint,
                    onTap: () => controller.toggleCuisine(cuisine),
                  );
                }).toList()
              : [
                  FilterOptionChip(
                    label: 'All',
                    selected: filters.selectedDistrictIds.isEmpty,
                    onTap: controller.clearDistricts,
                  ),
                  ...widget.districts.map((d) {
                    final selected = filters.selectedDistrictIds.contains(d.id);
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
