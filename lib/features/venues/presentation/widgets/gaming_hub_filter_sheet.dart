// lib/features/venues/presentation/widgets/gaming_hub_filter_sheet.dart
import 'package:flutter/material.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_filter_provider.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../core/widgets/liquid_glass.dart';

class GamingHubFilterSheet extends ConsumerWidget {
  final String categoryKey;
  final List<({String id, String name})> districts;

  const GamingHubFilterSheet({
    super.key,
    required this.categoryKey,
    required this.districts,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(venueFilterProvider(categoryKey));
    final controller = ref.read(venueFilterProvider(categoryKey).notifier);

    final currentRange = filters.hourlyRateRange ?? const RangeValues(0, 50);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          // Side padding lives inside the list, not around it: a list
          // clips whatever it paints past its own edges, which cut the
          // "Show results" button's glow off square at the sides.
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context)!.filtersTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                TextButton(
                  onPressed: controller.reset,
                  child: Text(AppLocalizations.of(context)!.resetFilters),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Text(
              AppLocalizations.of(context)!.hourlyRateRange(
                '\$${currentRange.start.toInt()}',
                '\$${currentRange.end.toInt()}',
              ),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            RangeSlider(
              min: 0,
              max: 50,
              divisions: 10,
              values: currentRange,
              labels: RangeLabels(
                '\$${currentRange.start.toInt()}',
                '\$${currentRange.end.toInt()}',
              ),
              onChanged: (range) => controller.setHourlyRateRange(range),
            ),

            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.filterDistrict,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterOptionChip(
                  label: AppLocalizations.of(context)!.seatFilterAllOption,
                  selected: filters.selectedDistrictIds.isEmpty,
                  onTap: controller.clearDistricts,
                ),
                ...districts.map((d) {
                  final selected = filters.selectedDistrictIds.contains(d.id);
                  return FilterOptionChip(
                    label: d.name,
                    selected: selected,
                    onTap: () => controller.toggleDistrict(d.id),
                  );
                }),
              ],
            ),

            const SizedBox(height: 24),
            GlassButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context)!.showResults),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
