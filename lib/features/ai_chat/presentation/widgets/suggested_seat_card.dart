// lib/features/ai_chat/presentation/widgets/suggested_seat_card.dart
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/chat_models.dart';
import '../../../booking/data/booking_model.dart';
import '../../../booking/data/seat_model.dart';
import '../../../booking/presentation/providers/booking_provider.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../booking/presentation/widgets/food_order_sheet.dart';
import '../../../booking/presentation/widgets/seat_detail_sheet.dart';
import '../../../booking/presentation/widgets/seat_photos.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Shown under an assistant message when the diner asked to book a table
/// and the AI found a real, currently-available seat for it (see ai-chat's
/// "Booking suggestion" step) — the chat equivalent of tapping a seat tile
/// on the venue's own booking screen, so the diner can review the same
/// details (type, capacity, description), edit party size/time, and
/// confirm right there without leaving the conversation. Styled to read as
/// a distinct "AI pick" rather than another plain text bubble — same
/// sparkle/primary-tinted language as the app bar and search bar's AI cues.
class SuggestedSeatCard extends ConsumerStatefulWidget {
  final SuggestedSeatInfo info;

  const SuggestedSeatCard({super.key, required this.info});

  @override
  ConsumerState<SuggestedSeatCard> createState() => _SuggestedSeatCardState();
}

class _SuggestedSeatCardState extends ConsumerState<SuggestedSeatCard>
    with SingleTickerProviderStateMixin {
  String? _bookingId;

  // Drives the card's entrance: a critically damped spring taking scale
  // and opacity from 0→1 together, so the card "materializes" into the
  // conversation rather than snapping in with the rest of the message list
  // (apple-design §12 — materialize, don't just fade). Started once in
  // didChangeDependencies (not initState) so MediaQuery is safe to read.
  late final AnimationController _enterController =
      AnimationController.unbounded(vsync: this, value: 0);
  bool _materializeStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_materializeStarted) return;
    _materializeStarted = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _enterController.value = 1;
    } else {
      _enterController.animateWith(
        SpringSimulation(appleSpring(response: 0.45), 0, 1, 0),
      );
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  void _openBookingSheet() {
    HapticsService.tap();
    final info = widget.info;
    final myBookings = ref.read(myBookingsProvider).valueOrNull ?? const [];
    BookingWithDetails? existing;
    for (final b in myBookings) {
      if (b.booking.seatId == info.seatId && !b.booking.isResolved) {
        existing = b;
        break;
      }
    }
    showSeatDetailSheet(
      context,
      seat: info.toSeat(),
      existingBooking: existing,
      initialPartySize: info.suggestedPartySize,
      initialTimeOfDay: info.requestedTimeOfDay,
      onBooked: (booking, _) {
        setState(() => _bookingId = booking.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final info = widget.info;
    // Empty while loading or if the fetch fails -- the card just keeps its
    // no-photo layout; photos are a bonus on top of the suggestion.
    final photos =
        ref.watch(seatPhotosProvider(info.seatId)).valueOrNull ??
        const <SeatPhoto>[];

    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        final t = _enterController.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.scale(
            // Grows from just under full size, anchored to the top where
            // it hangs off the assistant message above it — not from the
            // center, so it reads as arriving from that message rather
            // than blooming out of nowhere.
            scale: 0.94 + 0.06 * t,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.18),
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Photo header when the venue has uploaded photos of this
            // table -- seeing the actual spot is the strongest reason to
            // trust the AI's pick -- otherwise the compact "AI pick" strip.
            // AnimatedSize so the photo eases in once it's known the seat
            // has one, rather than the card jumping taller in one frame.
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: photos.isNotEmpty
                  ? _PhotoHeader(photos: photos)
                  : _AiPickStrip(label: l10n.aiSeatSuggestionLabel),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.seatName ?? l10n.seatDefaultName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.storefront_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          info.venueTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _FeaturePill(
                        icon: Icons.groups_outlined,
                        label: l10n.seatCapacityRange(
                          info.capacityMin,
                          info.capacityMax,
                        ),
                      ),
                      if (info.floor != null)
                        _FeaturePill(
                          icon: Icons.layers_outlined,
                          label: l10n.floorLabel(info.floor!),
                        ),
                      for (final t in info.seatType)
                        _FeaturePill(
                          icon: _seatTypeIcon(t),
                          label: seatTypeLabel(l10n, t),
                        ),
                    ],
                  ),
                  if (info.description != null &&
                      info.description!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      info.description!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (_bookingId != null) ...[
                    BookingStatusBanner(
                      bookingId: _bookingId!,
                      seatName: info.seatName,
                      // Reverts the card back to its pre-booking state
                      // (food prompt + Browse/Review buttons) once the
                      // cancel actually goes through, instead of leaving
                      // this card stuck showing a banner for a booking
                      // that no longer exists -- see the doc comment on
                      // BookingStatusBanner.onCancelled for the bug this
                      // fixes.
                      onCancelled: () => setState(() => _bookingId = null),
                    ),
                    OrderedFoodSummary(
                      bookingId: _bookingId!,
                      color: colorScheme.primary,
                    ),
                  ] else ...[
                    // Lets a diner queue up food for this table right from
                    // the AI's pick, same "Add food to your booking?"
                    // entry point the booking sheet itself offers (see
                    // SeatDetailSheet) — both just read/write
                    // cartProvider(info.venueId), so anything added here
                    // is already sitting there when "Review & book" opens
                    // that sheet, and gets attached to the booking the
                    // same way either door was used to add it.
                    FoodOrderPrompt(
                      venueId: info.venueId,
                      venueTitle: info.venueTitle,
                    ),
                    const SizedBox(height: 10),
                    // Side by side, not stacked — the AI's pick and "find
                    // one yourself" are both first-class ways to finish
                    // booking, not a primary action plus a fine-print
                    // afterthought underneath it.
                    Row(
                      children: [
                        Expanded(
                          child: PressFeedback(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                HapticsService.tap();
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => BookingScreen(
                                      venueId: info.venueId,
                                      venueTitle: info.venueTitle,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.grid_view_outlined,
                                size: 17,
                              ),
                              label: Text(
                                l10n.browseAllSeatsButton,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PressFeedback(
                            child: FilledButton.icon(
                              onPressed: _openBookingSheet,
                              icon: const Icon(
                                Icons.event_available_outlined,
                                size: 18,
                              ),
                              label: Text(
                                l10n.aiSeatSuggestionButton,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The card's top when the seat has no photos: a slim primary-tinted strip
/// with the AI sparkle -- same "this came from the AI" language as the app
/// bar icon and the search bar's sparkle.
class _AiPickStrip extends StatelessWidget {
  final String label;

  const _AiPickStrip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      color: colorScheme.primary.withValues(alpha: 0.10),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 14, color: colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The card's top when the seat has photos: its main photo, full width,
/// with the AI pick label over it and a "View N photos" button that opens
/// them all in the fullscreen gallery. The whole photo is tappable too.
/// No [Hero] here (unlike the seat sheet's strip): the same seat can be
/// suggested in more than one message of a chat, and two identical hero
/// tags on one screen would break the transition.
class _PhotoHeader extends StatelessWidget {
  final List<SeatPhoto> photos;

  const _PhotoHeader({required this.photos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: 2 / 1,
      child: GestureDetector(
        onTap: () => openSeatPhotoGallery(context, photos),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SeatPhotoImage(photo: photos.first),
            // Darkens just the top and bottom edges so the two labels stay
            // legible on any photo, while the middle stays untouched.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x66000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x80000000),
                  ],
                  stops: [0, 0.35, 0.6, 1],
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: _OverlayPill(
                icon: Icons.auto_awesome,
                label: l10n.aiSeatSuggestionLabel,
                textStyle: theme.textTheme.labelSmall,
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: PressFeedback(
                child: _OverlayPill(
                  icon: Icons.photo_library_outlined,
                  label: l10n.viewSeatPhotosButton(photos.length),
                  textStyle: theme.textTheme.labelMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark translucent icon+label pill laid over a photo.
class _OverlayPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final TextStyle? textStyle;

  const _OverlayPill({required this.icon, required this.label, this.textStyle});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: textStyle?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _seatTypeIcon(String type) {
  switch (type) {
    case 'outdoor':
      return Icons.deck_outlined;
    case 'window':
      return Icons.window_outlined;
    case 'tv':
      return Icons.tv_outlined;
    case 'private_room':
      return Icons.meeting_room_outlined;
    case 'bar_counter':
      return Icons.local_bar_outlined;
    default:
      return Icons.table_restaurant_outlined;
  }
}

/// Small icon+label pill used for the card's capacity/floor/feature facts
/// — reads more like scannable at-a-glance info than a row of generic
/// Material [Chip]s would.
class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeaturePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
