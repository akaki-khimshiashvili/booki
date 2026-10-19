// lib/features/venues/presentation/widgets/fullscreen_gallery.dart
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Minimal shape the gallery needs — deliberately decoupled from
/// [VenueMediaItem]/[VenueDish] so it can show photos from either (venue
/// media rows, or individual dish photos) without those two models having
/// anything to do with each other. Build one with `.toGalleryPhoto()` (see
/// the extensions below) at each call site.
class GalleryPhoto {
  final String id;
  final String url;

  const GalleryPhoto({required this.id, required this.url});
}

/// Shared by every photo grid that opens a fullscreen viewer (venue detail's
/// Highlights strip and Menu/food grid, the AI chat venue preview's cover
/// photo, menu grid, and dish photos) so a photo tapped anywhere has a tag
/// unique enough to fly from — keyed by the photo's own row id.
String mediaHeroTag(String mediaId) => 'venue-media-$mediaId';

/// The tapped photo flies into place via [Hero] while the backdrop blurs
/// and dims in over the transition, instead of snapping in instantly.
Route<void> galleryRoute({
  required List<GalleryPhoto> items,
  required int initialIndex,
}) {
  return PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) {
      return FullscreenGallery(items: items, initialIndex: initialIndex);
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return AnimatedBuilder(
        animation: curved,
        builder: (context, fadingChild) {
          return Stack(
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: 20 * curved.value,
                    sigmaY: 20 * curved.value,
                  ),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.4 * curved.value),
                  ),
                ),
              ),
              fadingChild!,
            ],
          );
        },
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

class FullscreenGallery extends StatefulWidget {
  final List<GalleryPhoto> items;
  final int initialIndex;

  const FullscreenGallery({
    super.key,
    required this.items,
    required this.initialIndex,
  });

  @override
  State<FullscreenGallery> createState() => _FullscreenGalleryState();
}

class _FullscreenGalleryState extends State<FullscreenGallery> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // No blur/dim layer here — galleryRoute's transitionsBuilder owns
        // that (animated, growing in with the transition) so it isn't
        // doubled up with an always-on full-strength blur snapping in the
        // instant this widget itself fades in.
        body: Stack(
          children: [
            SafeArea(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.items.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () {},
                    child: Center(
                      child: Hero(
                        tag: mediaHeroTag(widget.items[index].id),
                        child: InteractiveViewer(
                          child: Image(
                            image: CachedNetworkImageProvider(
                              widget.items[index].url,
                            ),
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white54,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: CircleAvatar(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
