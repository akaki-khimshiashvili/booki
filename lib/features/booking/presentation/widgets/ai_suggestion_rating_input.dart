// lib/features/booking/presentation/widgets/ai_suggestion_rating_input.dart
import 'package:flutter/material.dart';
import '../../../../core/services/haptics_service.dart';

/// A 1-10 segmented picker for "how good was the AI's suggestion" —
/// mirrors [StarRatingInput]'s tap+haptic pattern, but as evenly-sized
/// number segments (rather than stars) since the scale is wider than 5.
class AiSuggestionRatingInput extends StatelessWidget {
  final int? value;
  final ValueChanged<int> onChanged;

  const AiSuggestionRatingInput({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: List.generate(10, (index) {
        final segmentValue = index + 1;
        final selected = segmentValue == value;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: GestureDetector(
              onTap: () {
                HapticsService.tap();
                onChanged(segmentValue);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$segmentValue',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
