// lib/features/venues/presentation/widgets/venue_search_bar.dart
import 'package:flutter/material.dart';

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: 'Search venues...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              controller: TextEditingController(text: initialValue)
                ..selection = TextSelection.collapsed(
                  offset: initialValue.length,
                ),
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: activeFilterCount > 0,
            label: Text('$activeFilterCount'),
            child: IconButton.filledTonal(
              onPressed: onFilterTap,
              icon: const Icon(Icons.tune),
            ),
          ),
        ],
      ),
    );
  }
}
