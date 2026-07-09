// lib/features/venues/presentation/widgets/restaurant_filter_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_filter_provider.dart';
import '../../../../core/utils/text_formatting.dart';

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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Filters',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: controller.reset,
                    child: const Text('Reset'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text('Sort by', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Recommended'),
                    selected: filters.sortOption == VenueSortOption.recommended,
                    onSelected: (_) =>
                        controller.setSortOption(VenueSortOption.recommended),
                  ),
                  ChoiceChip(
                    label: const Text('Highest rated'),
                    selected:
                        filters.sortOption == VenueSortOption.ratingHighToLow,
                    onSelected: (_) => controller.setSortOption(
                      VenueSortOption.ratingHighToLow,
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Lowest rated'),
                    selected:
                        filters.sortOption == VenueSortOption.ratingLowToHigh,
                    onSelected: (_) => controller.setSortOption(
                      VenueSortOption.ratingLowToHigh,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              Text('Price', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: priceTierLabels.entries.map((entry) {
                  final selected = filters.selectedPriceTiers.contains(
                    entry.key,
                  );
                  return FilterChip(
                    label: Text(entry.value),
                    selected: selected,
                    onSelected: (_) => controller.togglePriceTier(entry.key),
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),
              Text('Cuisine', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: availableCuisines.map((cuisine) {
                  final selected = filters.selectedCuisines.contains(cuisine);
                  return FilterChip(
                    label: Text(formatEnumLabel(cuisine)),
                    selected: selected,
                    onSelected: (_) => controller.toggleCuisine(cuisine),
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),
              Text('District', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: filters.selectedDistrictId == null,
                    onSelected: (_) => controller.setDistrict(null),
                  ),
                  ...districts.map((d) {
                    final selected = filters.selectedDistrictId == d.id;
                    return ChoiceChip(
                      label: Text(d.name),
                      selected: selected,
                      onSelected: (_) =>
                          controller.setDistrict(selected ? null : d.id),
                    );
                  }),
                ],
              ),

              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Show results'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}
