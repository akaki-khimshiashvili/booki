// lib/features/venues/presentation/widgets/venue_search_bar.dart
import 'package:flutter/material.dart';
import '../../../../core/widgets/liquid_glass.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// The category screen's search field + filter-sheet trigger, built on the
/// shared [GlassSearchField] primitive — same glass material and animated
/// accent focus ring used everywhere else text search appears in the app.
class VenueSearchBar extends StatelessWidget {
  final String initialValue;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilterTap;
  final int activeFilterCount;

  const VenueSearchBar({
    super.key,
    required this.initialValue,
    required this.onChanged,
    required this.onFilterTap,
    required this.activeFilterCount,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: GlassSearchField(
              hintText: l10n.venueSearchHint,
              initialValue: initialValue,
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: 10),
          Badge(
            isLabelVisible: activeFilterCount > 0,
            label: Text('$activeFilterCount'),
            backgroundColor: colorScheme.primary,
            child: GlassIconButton(
              size: 48,
              onPressed: onFilterTap,
              icon: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
    );
  }
}
