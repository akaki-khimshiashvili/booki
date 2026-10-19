// lib/features/booking/presentation/widgets/seat_photos.dart
//
// A seat's photos (uploaded by the venue in booki-partner): the thumbnail
// strip shown in the seat sheet, plus the shared image/gallery helpers the
// AI chat's suggested-seat card uses for its own photo header.
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../../../venues/presentation/widgets/fullscreen_gallery.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Opens [photos] in the app's shared fullscreen gallery (the same one
/// venue detail uses), starting at [initialIndex].
void openSeatPhotoGallery(
  BuildContext context,
  List<SeatPhoto> photos, {
  int initialIndex = 0,
}) {
  if (photos.isEmpty) return;
  HapticsService.tap();
  Navigator.of(context).push(
    galleryRoute(
      items: [for (final p in photos) GalleryPhoto(id: p.id, url: p.url)],
      initialIndex: initialIndex,
    ),
  );
}

/// A seat photo filling its box, with the app's usual shimmer while it
/// loads and a quiet placeholder if it fails.
class SeatPhotoImage extends StatelessWidget {
  final SeatPhoto photo;

  const SeatPhotoImage({super.key, required this.photo});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Image(
      image: CachedNetworkImageProvider(photo.url),
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return AppShimmer(child: Container(color: Colors.grey.shade300));
      },
      errorBuilder: (_, _, _) => Container(
        color: colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// "Photos" row in the seat sheet: a horizontal strip of thumbnails that
/// open the fullscreen gallery. Takes no space at all when the seat has no
/// photos (or they failed to load) -- most seats won't have any at first,
/// and an empty "Photos" section would just be noise.
class SeatPhotoStrip extends ConsumerWidget {
  final String seatId;

  const SeatPhotoStrip({super.key, required this.seatId});

  static const _thumbHeight = 92.0;
  static const _thumbWidth = 124.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final photosAsync = ref.watch(seatPhotosProvider(seatId));

    // AnimatedSize so the strip eases in once photos arrive instead of
    // shoving the booking form down in one jump.
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: photosAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Row(
            children: [
              ShimmerBox(
                width: _thumbWidth,
                height: _thumbHeight,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              SizedBox(width: 8),
              ShimmerBox(
                width: _thumbWidth,
                height: _thumbHeight,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
            ],
          ),
        ),
        error: (_, _) => const SizedBox(width: double.infinity),
        data: (photos) {
          if (photos.isEmpty) return const SizedBox(width: double.infinity);
          return Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.seatPhotosTitle, style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                SizedBox(
                  height: _thumbHeight,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final photo = photos[i];
                      return PressFeedback(
                        child: GestureDetector(
                          onTap: () => openSeatPhotoGallery(
                            context,
                            photos,
                            initialIndex: i,
                          ),
                          child: Hero(
                            tag: mediaHeroTag(photo.id),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: _thumbWidth,
                                height: _thumbHeight,
                                child: SeatPhotoImage(photo: photo),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
