// lib/features/venues/presentation/widgets/star_rating_input.dart
import 'package:flutter/material.dart';
import '../../../../core/services/haptics_service.dart';

class StarRatingInput extends StatelessWidget {
  final int rating;
  final ValueChanged<int> onChanged;

  const StarRatingInput({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starValue = index + 1;
        return GestureDetector(
          onTap: () {
            HapticsService.tap();
            onChanged(starValue);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Icon(
              starValue <= rating ? Icons.star : Icons.star_border,
              size: 32,
              color: Colors.amber,
            ),
          ),
        );
      }),
    );
  }
}
