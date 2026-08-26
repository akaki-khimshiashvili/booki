// lib/features/venues/presentation/widgets/venue_card_skeleton.dart
import 'package:flutter/material.dart';
import '../../../../core/widgets/shimmer_box.dart';

class VenueCardSkeleton extends StatelessWidget {
  const VenueCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: AppShimmer(
        // Shimmer paints its animated gradient as a mask over whatever's
        // opaque here, so the fill color underneath never actually shows
        // through — only its shape does. Any opaque color works.
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(color: Theme.of(context).colorScheme.surfaceContainerHigh),
          ),
        ),
      ),
    );
  }
}

class VenueListSkeleton extends StatelessWidget {
  final int itemCount;

  const VenueListSkeleton({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      itemBuilder: (context, index) => const VenueCardSkeleton(),
    );
  }
}
