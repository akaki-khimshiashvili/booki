// lib/features/venues/presentation/widgets/venue_preview_page.dart
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/venue_detail_provider.dart';
import '../../data/venue_detail_model.dart';
import '../screens/venue_detail_screen.dart';
import 'fullscreen_gallery.dart';
import 'venue_photo_sections.dart';
import '../../../../core/utils/cuisine_labels.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../ai_chat/presentation/book_with_ai.dart';
import '../../../ai_chat/presentation/widgets/chat_venue_card.dart'
    show ChatBookingScope;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../favorites/presentation/widgets/favorite_button.dart';
import '../../../../core/widgets/load_error_view.dart';

/// Pushes [VenuePreviewPage] with a custom transition: the venue's cover
/// photo (tagged [heroTag] on both ends) flies from wherever it was tapped
/// into an inset, rounded panel, while the previous screen blurs and dims
/// behind it — never a plain, edge-to-edge fullscreen page.
///
/// Opened from inside Booki AI (a [ChatBookingScope] above [context]), the
/// panel's "Book a table" hands the booking back to that same conversation
/// instead of starting a second chat on top of it.
void openVenuePreview(
  BuildContext context, {
  required String venueId,
  required String heroTag,
}) {
  final chatScope = ChatBookingScope.maybeOf(context);
  Navigator.of(context).push(
    _venuePreviewRoute(
      venueId: venueId,
      heroTag: heroTag,
      onBookInChat: chatScope?.onBook,
    ),
  );
}

Route<void> _venuePreviewRoute({
  required String venueId,
  required String heroTag,
  void Function(String venueId, String venueTitle)? onBookInChat,
}) {
  return PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, animation, secondaryAnimation) {
      return VenuePreviewPage(
        venueId: venueId,
        heroTag: heroTag,
        onClose: () => Navigator.of(context).pop(),
        onBookInChat: onBookInChat,
      );
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return Stack(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: AnimatedBuilder(
              animation: curved,
              builder: (context, _) => BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 16 * curved.value,
                  sigmaY: 16 * curved.value,
                ),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45 * curved.value),
                ),
              ),
            ),
          ),
          FadeTransition(opacity: curved, child: child),
        ],
      );
    },
  );
}

/// Destination page for [ChatVenueCard]'s expand-from-tap-point animation.
/// Renders as an inset, rounded panel (never edge-to-edge) so the blurred
/// backdrop from [_venuePreviewRoute] stays visible around it.
class VenuePreviewPage extends ConsumerWidget {
  final String venueId;
  final String heroTag;
  final VoidCallback onClose;
  final void Function(String venueId, String venueTitle)? onBookInChat;

  const VenuePreviewPage({
    super.key,
    required this.venueId,
    required this.heroTag,
    required this.onClose,
    this.onBookInChat,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(venueDetailProvider(venueId));
    final mediaAsync = ref.watch(venueMediaProvider(venueId));
    final dishesAsync = ref.watch(venueDishesProvider(venueId));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Stack(
              children: [
                detailAsync.when(
                  data: (venue) => _PreviewContent(
                    venue: venue,
                    mediaAsync: mediaAsync,
                    dishesAsync: dishesAsync,
                    heroTag: heroTag,
                    onBookInChat: onBookInChat,
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => LoadErrorView(
                    error: err,
                    onRetry: () => ref.invalidate(venueDetailProvider(venueId)),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: PressFeedback(
                    child: CircleAvatar(
                      backgroundColor: Colors.black.withValues(alpha: 0.5),
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: onClose,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: PressFeedback(child: FavoriteButton(venueId: venueId)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewContent extends StatelessWidget {
  final VenueDetail venue;
  final AsyncValue<List<VenueMediaItem>> mediaAsync;
  final AsyncValue<List<VenueDish>> dishesAsync;
  final String heroTag;
  final void Function(String venueId, String venueTitle)? onBookInChat;

  const _PreviewContent({
    required this.venue,
    required this.mediaAsync,
    required this.dishesAsync,
    required this.heroTag,
    this.onBookInChat,
  });

  void _book(BuildContext context) {
    final inChat = onBookInChat;
    if (inChat != null) {
      Navigator.of(context).pop();
      inChat(venue.id, venue.title);
      return;
    }
    bookTableWithAi(context, venueId: venue.id, venueTitle: venue.title);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _CoverPhoto(mediaAsync: mediaAsync, heroTag: heroTag),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                venue.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  ..._buildStars(venue.ratingAvg),
                  const SizedBox(width: 6),
                  Text(
                    '${venue.ratingAvg.toStringAsFixed(1)} (${venue.ratingCount})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (venue.addressLine != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        venue.addressLine!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (venue.cuisines.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: venue.cuisines
                      .take(4)
                      .map(
                        (c) => Chip(
                          label: Text(
                            cuisineLabel(AppLocalizations.of(context)!, c),
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      )
                      .toList(),
                ),
              ],
              // Booking is the primary action for this panel, so it sits
              // right under the essentials — the menu below is supporting
              // content, not something to scroll past to book.
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: PressFeedback(
                  child: FilledButton.icon(
                    onPressed: () => _book(context),
                    icon: const Icon(Icons.event_seat_outlined),
                    label: Text(l10n.bookATable),
                  ),
                ),
              ),
            ],
          ),
        ),
        // The real menu — every dish from venue_dishes with its price and
        // (when available) photo and prep time, not just the handful that
        // happen to have a photo. This is what a diner tapping a venue
        // card straight out of an AI chat reply actually wants to see:
        // the same real menu the AI itself was already grounding its
        // recommendation in. showSearch on (same as the venue detail
        // page's own Menu tab) since this compact panel can still carry a
        // venue's full menu — scrolling all of it to find one dish
        // doesn't scale any better here than it does there.
        FullMenuSection(
          venueId: venue.id,
          dishesAsync: dishesAsync,
          showSearch: true,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: SizedBox(
            width: double.infinity,
            child: PressFeedback(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => VenueDetailScreen(venueId: venue.id),
                  ),
                ),
                child: Text(l10n.seeFullDetails),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildStars(double rating) {
    final rounded = rating.round().clamp(0, 5);
    return List.generate(
      5,
      (i) => Icon(
        i < rounded ? Icons.star : Icons.star_border,
        size: 14,
        color: Colors.amber,
      ),
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  final AsyncValue<List<VenueMediaItem>> mediaAsync;
  final String heroTag;

  const _CoverPhoto({required this.mediaAsync, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Hero(
        tag: heroTag,
        child: mediaAsync.when(
          data: (mediaList) {
            VenueMediaItem? cover;
            if (mediaList.isNotEmpty) {
              cover = mediaList.firstWhere(
                (m) => m.category == 'exterior' || m.category == 'interior',
                orElse: () => mediaList.first,
              );
            }
            if (cover == null) return Container(color: Colors.grey.shade300);
            final coverItem = cover;
            // No inner Hero here — this Image already sits inside the
            // outer Hero(tag: heroTag) that flew it in from the chat card,
            // and Flutter forbids nesting one Hero inside another. The
            // gallery this opens still gets the animated blur/fade from
            // galleryRoute; it just doesn't also fly from this exact spot.
            return PressFeedback(
              scale: 0.98,
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  galleryRoute(
                    items: mediaList
                        .map((m) => GalleryPhoto(id: m.id, url: m.url))
                        .toList(),
                    initialIndex: mediaList.indexOf(coverItem),
                  ),
                ),
                child: Image(
                  image: CachedNetworkImageProvider(coverItem.url),
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return AppShimmer(
                      child: Container(color: Colors.grey.shade300),
                    );
                  },
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.grey.shade300,
                    child: const Icon(Icons.image_not_supported_outlined),
                  ),
                ),
              ),
            );
          },
          loading: () =>
              AppShimmer(child: Container(color: Colors.grey.shade200)),
          error: (_, _) => Container(color: Colors.grey.shade300),
        ),
      ),
    );
  }
}
