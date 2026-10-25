// lib/features/booking/presentation/widgets/booking_card.dart
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_item_model.dart';
import '../../data/booking_model.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../screens/booking_screen.dart';
import 'seat_detail_sheet.dart' show confirmCancelBookingRequest;
import 'seat_photos.dart';
import '../../../venues/presentation/screens/venue_detail_screen.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/utils/tbilisi_time.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// One booking, shared between the home screen and the Bookings tab so a
/// booking looks identical wherever it shows.
///
/// Upcoming ones (requested or confirmed) get the full card -- seat photos,
/// time, party size, food order, and the one-hour "Still coming?" prompt --
/// because that's what the diner actually needs on the way there. Resolved
/// ones (declined/completed/expired) stay a compact history row.
///
/// Tapping either one expands it in place -- the full food order (or a
/// note that nothing was ordered) plus buttons to the venue's live seating
/// and its venue page -- rather than navigating away on the first tap.
///
/// Swipeable to remove for anything that isn't a currently-active
/// reservation (see [Booking.isDeletable]); active ones can't be dismissed
/// since the venue is actively honoring them.
class BookingCard extends ConsumerWidget {
  final BookingWithDetails booking;

  /// Draws attention to this card -- set briefly when the diner arrives
  /// from tapping its reminder notification.
  final bool highlighted;

  const BookingCard({
    super.key,
    required this.booking,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = booking.booking.isResolved
        ? _CompactBookingRow(booking: booking)
        : _UpcomingBookingCard(booking: booking, highlighted: highlighted);

    if (!booking.booking.isDeletable) {
      return card;
    }

    return Dismissible(
      key: ValueKey(booking.booking.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.error,
          borderRadius: BorderRadius.circular(
            booking.booking.isResolved ? 16 : 24,
          ),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmRemove(context, booking.booking),
      onDismissed: (_) async {
        HapticsService.tap();
        final b = booking.booking;
        final repo = ref.read(bookingRepositoryProvider);
        final messenger = ScaffoldMessenger.maybeOf(context);
        final l10n = AppLocalizations.of(context)!;
        try {
          // A still-open request is withdrawn; anything else just leaves
          // the diner's list.
          if (b.isPending && !b.isExpired) {
            await repo.deleteBooking(b.id);
          } else {
            await repo.hideBookings([b.id]);
          }
        } on AppFailure {
          messenger?.showSnackBar(
            SnackBar(content: Text(l10n.cancelBookingFailedMessage)),
          );
        } finally {
          // Either way the list re-reads the truth: gone, or back if the
          // server refused.
          ref.invalidate(myBookingsProvider);
        }
      },
      child: card,
    );
  }
}

Future<bool> _confirmRemove(BuildContext context, Booking booking) async {
  final l10n = AppLocalizations.of(context)!;
  final isPending = booking.isPending && !booking.isExpired;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        isPending ? l10n.cancelBookingRequestTitle : l10n.removeBookingTitle,
      ),
      content: Text(
        isPending
            ? l10n.cancelBookingRequestMessage
            : l10n.removeBookingMessage,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.keepItButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(isPending ? l10n.cancelRequestButton : l10n.removeButton),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

(Color, String) _statusStyle(AppLocalizations l10n, Booking b) => switch (b) {
  _ when b.isDeclined => (Colors.red, l10n.bookingStatusDeclined),
  _ when b.isCompleted => (Colors.grey, l10n.bookingStatusCompleted),
  _ when b.isExpired => (Colors.grey, l10n.bookingStatusExpired),
  _ when b.isConfirmed => (Colors.green, l10n.bookingStatusConfirmed),
  _ => (Colors.orange, l10n.bookingStatusPending),
};

/// "Cancel this booking?" for a confirmed booking -- separate from the
/// pending-request dialog, since this one gives up a table the venue has
/// already set aside.
Future<bool> _confirmCancelConfirmedBooking(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.arrivalCancelConfirmTitle),
      content: Text(l10n.arrivalCancelConfirmMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.keepItButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          child: Text(l10n.arrivalCancelButton),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

void _openVenuePage(BuildContext context, BookingWithDetails booking) {
  HapticsService.tap();
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => VenueDetailScreen(venueId: booking.booking.venueId),
    ),
  );
}

void _openVenueSeats(BuildContext context, BookingWithDetails booking) {
  HapticsService.tap();
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => BookingScreen(
        venueId: booking.booking.venueId,
        venueTitle: booking.venueTitle,
      ),
    ),
  );
}

Duration _motion(BuildContext context, int ms) =>
    (MediaQuery.maybeOf(context)?.disableAnimations ?? false)
    ? Duration.zero
    : Duration(milliseconds: ms);

// ---------------------------------------------------------------------------
// Upcoming booking: the full card
// ---------------------------------------------------------------------------

class _UpcomingBookingCard extends ConsumerStatefulWidget {
  final BookingWithDetails booking;
  final bool highlighted;

  const _UpcomingBookingCard({
    required this.booking,
    required this.highlighted,
  });

  @override
  ConsumerState<_UpcomingBookingCard> createState() =>
      _UpcomingBookingCardState();
}

class _UpcomingBookingCardState extends ConsumerState<_UpcomingBookingCard> {
  // Arriving from a reminder tap opens the booking already expanded.
  late bool _expanded = widget.highlighted;

  @override
  void didUpdateWidget(covariant _UpcomingBookingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.highlighted && !oldWidget.highlighted) _expanded = true;
  }

  bool _cancelling = false;

  void _toggle() {
    HapticsService.tap();
    setState(() => _expanded = !_expanded);
  }

  /// A pending request is simply withdrawn (deleted, as everywhere else in
  /// the app); a confirmed booking is cancelled on the server, which also
  /// frees the seat if nothing else is booked on it.
  Future<void> _cancelReservation() async {
    final b = widget.booking.booking;
    HapticsService.tap();
    final bool confirmed;
    if (b.isPending) {
      confirmed = await confirmCancelBookingRequest(context);
    } else {
      confirmed = await _confirmCancelConfirmedBooking(context);
    }
    if (!confirmed || !mounted) return;

    setState(() => _cancelling = true);
    final repo = ref.read(bookingRepositoryProvider);
    try {
      if (b.isPending) {
        await repo.deleteBooking(b.id);
      } else {
        await repo.respondToArrivalReminder(bookingId: b.id, coming: false);
      }
      await NotificationService.cancelBookingReminder(b.id);
      HapticsService.tap();
      ref.invalidate(myBookingsProvider);
    } on AppFailure {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.cancelBookingFailedMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final highlighted = widget.highlighted;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final b = booking.booking;
    final (statusColor, statusLabel) = _statusStyle(l10n, b);

    final photos =
        ref.watch(seatPhotosProvider(b.seatId)).valueOrNull ??
        const <SeatPhoto>[];
    final items =
        ref.watch(bookingItemsProvider(b.id)).valueOrNull ??
        const <BookingItem>[];
    // Only confirmed bookings can ever show the prompt, so only they need
    // to keep re-checking the clock.
    final now = b.isConfirmed
        ? ref.watch(clockTickProvider).valueOrNull ?? DateTime.now()
        : DateTime.now();

    final needsAnswer = b.needsArrivalAnswer(now);
    final answeredComing = b.isConfirmed && b.guestConfirmedAt != null;

    final subtitle = [
      booking.seatName,
      if (booking.seatFloor != null) l10n.floorLabel(booking.seatFloor!),
    ].join(' · ');

    return AnimatedContainer(
      duration: _motion(context, 350),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          width: 2,
          color: highlighted ? colorScheme.primary : Colors.transparent,
        ),
        boxShadow: [
          BoxShadow(
            color: highlighted
                ? colorScheme.primary.withValues(alpha: 0.25)
                : colorScheme.shadow.withValues(alpha: 0.06),
            blurRadius: highlighted ? 24 : 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BookingHero(
              photos: photos,
              venueCoverUrl: booking.venueCoverImageUrl,
              statusColor: statusColor,
              statusLabel: statusLabel,
              expanded: _expanded,
            ),
            // Tapping the info block expands/collapses the card; the photo
            // and the prompt's buttons keep their own taps.
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              booking.venueTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.3,
                                height: 1.1,
                              ),
                            ),
                          ),
                          _ExpandChevron(expanded: _expanded),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _FactRow(booking: b, items: items),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: _motion(context, 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      // null while loading, so the order section shows a
                      // placeholder instead of briefly claiming "no food".
                      child: _BookingDetails(
                        booking: booking,
                        items: ref
                            .watch(bookingItemsProvider(b.id))
                            .valueOrNull,
                        onCancel: _cancelReservation,
                        cancelling: _cancelling,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            AnimatedSize(
              duration: _motion(context, 300),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: needsAnswer
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: _ArrivalPrompt(booking: booking),
                    )
                  : answeredComing
                  ? const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: _ArrivalConfirmedRow(),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top of the card: the seat's own photos, swipeable, when the venue has
/// uploaded any -- the diner sees exactly where they'll sit. Falls back to
/// the venue's cover photo, then to a quiet tinted block. The status sits
/// on a frosted pill over the image.
class _BookingHero extends StatefulWidget {
  final List<SeatPhoto> photos;
  final String? venueCoverUrl;
  final Color statusColor;
  final String statusLabel;
  final bool expanded;

  const _BookingHero({
    required this.photos,
    required this.venueCoverUrl,
    required this.statusColor,
    required this.statusLabel,
    required this.expanded,
  });

  @override
  State<_BookingHero> createState() => _BookingHeroState();
}

class _BookingHeroState extends State<_BookingHero> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final cover = widget.venueCoverUrl;

    final Widget image;
    if (photos.isNotEmpty) {
      image = PageView.builder(
        itemCount: photos.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => openSeatPhotoGallery(context, photos, initialIndex: i),
          child: SeatPhotoImage(photo: photos[i]),
        ),
      );
    } else if (cover != null) {
      image = Image(
        image: CachedNetworkImageProvider(cover),
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return AppShimmer(child: Container(color: Colors.grey.shade300));
        },
        errorBuilder: (_, _, _) => _HeroFallback(color: widget.statusColor),
      );
    } else {
      image = _HeroFallback(color: widget.statusColor);
    }

    final hasImage = photos.isNotEmpty || cover != null;
    // Expanding the card lets the photo grow taller too, so the whole
    // card reads as opening up rather than just a panel sliding out.
    final targetRatio = !hasImage
        ? 3 / 1
        : widget.expanded
        ? 16 / 10
        : 2 / 1;

    return TweenAnimationBuilder<double>(
      tween: Tween(end: targetRatio),
      duration: _motion(context, 320),
      curve: Curves.easeOutCubic,
      builder: (context, ratio, child) =>
          AspectRatio(aspectRatio: ratio, child: child),
      child: Stack(
        fit: StackFit.expand,
        children: [
          image,
          // Just enough shade at the top edge to keep the pills legible
          // on a bright photo; ignores touches so swiping still works.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x59000000), Color(0x00000000)],
                  stops: [0, 0.45],
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: _GlassPill(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: widget.statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(widget.statusLabel),
                ],
              ),
            ),
          ),
          if (photos.length > 1) ...[
            Positioned(
              top: 12,
              right: 12,
              child: _GlassPill(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${_page + 1}/${photos.length}',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: IgnorePointer(
                child: _PageDots(count: photos.length, index: _page),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroFallback extends StatelessWidget {
  final Color color;

  const _HeroFallback({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: color.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: Icon(Icons.event_seat_outlined, color: color, size: 34),
    );
  }
}

/// Small frosted label over a photo -- a blurred, darkened slice of the
/// image behind it rather than a flat opaque chip.
class _GlassPill extends StatelessWidget {
  final Widget child;

  const _GlassPill({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          color: Colors.black.withValues(alpha: 0.38),
          child: DefaultTextStyle.merge(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  final int count;
  final int index;

  const _PageDots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: _motion(context, 220),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            width: i == index ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: i == index ? 0.95 : 0.55),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// When / how many / food, as three equal tiles -- the three things a
/// diner glances at on the way to the venue.
class _FactRow extends StatelessWidget {
  final Booking booking;
  final List<BookingItem> items;

  const _FactRow({required this.booking, required this.items});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final start = toTbilisi(booking.startTime);
    final today = toTbilisi(DateTime.now());
    final isToday =
        start.year == today.year &&
        start.month == today.month &&
        start.day == today.day;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _FactTile(
              icon: Icons.schedule_rounded,
              value: formatTbilisiClock(booking.startTime),
              caption: isToday
                  ? l10n.todayLabel
                  : '${start.month}/${start.day}',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FactTile(
              icon: Icons.people_alt_outlined,
              value: '${booking.partySize}',
              caption: l10n.bookingGuestsLabel,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FactTile(
              icon: Icons.restaurant_menu_rounded,
              value: items.isEmpty
                  ? l10n.noFoodOrderedLabel
                  : l10n.dishCount(items.totalQuantity),
              caption: items.isEmpty
                  ? l10n.bookingFoodLabel
                  : l10n.priceGel(items.totalPrice.toStringAsFixed(2)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String caption;

  const _FactTile({
    required this.icon,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.1,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandChevron extends StatelessWidget {
  final bool expanded;

  const _ExpandChevron({required this.expanded});

  @override
  Widget build(BuildContext context) {
    return AnimatedRotation(
      turns: expanded ? 0.5 : 0,
      duration: _motion(context, 260),
      curve: Curves.easeOutCubic,
      child: Icon(
        Icons.expand_more_rounded,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// The expanded part of a booking: its food order, then the two ways
/// onward -- the venue's live seating, or its venue page.
class _BookingDetails extends StatelessWidget {
  final BookingWithDetails booking;

  /// null while the order is still loading.
  final List<BookingItem>? items;

  /// Only upcoming bookings can be cancelled -- null hides the action.
  final VoidCallback? onCancel;
  final bool cancelling;

  const _BookingDetails({
    required this.booking,
    required this.items,
    this.onCancel,
    this.cancelling = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OrderSection(items: items),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: PressFeedback(
                child: OutlinedButton.icon(
                  onPressed: () => _openVenueSeats(context, booking),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: const Icon(Icons.event_seat_outlined, size: 18),
                  label: Text(
                    l10n.liveSeatingButton,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PressFeedback(
                child: FilledButton.tonalIcon(
                  onPressed: () => _openVenuePage(context, booking),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: const Icon(Icons.storefront_outlined, size: 18),
                  label: Text(
                    l10n.venuePageButton,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (onCancel != null) ...[
          const SizedBox(height: 6),
          // Quieter than the two buttons above, and last -- it's the one
          // action that can't be undone.
          TextButton.icon(
            onPressed: cancelling ? null : onCancel,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size.fromHeight(44),
            ),
            icon: cancelling
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                : const Icon(Icons.event_busy_outlined, size: 18),
            label: Text(
              booking.booking.isPending
                  ? l10n.cancelRequestButton
                  : l10n.arrivalCancelButton,
            ),
          ),
        ],
      ],
    );
  }
}

/// Everything that was ordered with a total, or -- so the expanded card
/// never has an unexplained gap -- a short note that nothing was.
class _OrderSection extends StatelessWidget {
  final List<BookingItem>? items;

  const _OrderSection({required this.items});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = this.items;
    final lineStyle = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final mutedLineStyle = lineStyle?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    final Widget body;
    if (items == null) {
      body = const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(width: 180, height: 14),
          SizedBox(height: 8),
          ShimmerBox(width: 130, height: 14),
        ],
      );
    } else if (items.isEmpty) {
      body = Row(
        children: [
          Icon(
            Icons.no_meals_outlined,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l10n.noFoodOrderedMessage, style: mutedLineStyle),
          ),
        ],
      );
    } else {
      body = Column(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 32,
                    child: Text('${item.quantity}×', style: mutedLineStyle),
                  ),
                  Expanded(child: Text(item.dishName, style: lineStyle)),
                  if (item.unitPrice != null) ...[
                    const SizedBox(width: 8),
                    Text(item.lineTotal.toStringAsFixed(2), style: lineStyle),
                  ],
                ],
              ),
            ),
          Divider(height: 14, color: colorScheme.outlineVariant),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.orderTotalLabel,
                  style: lineStyle?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                l10n.priceGel(items.totalPrice.toStringAsFixed(2)),
                style: lineStyle?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.restaurant_menu_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.yourOrderTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          body,
        ],
      ),
    );
  }
}

/// "Still coming at 19:00?" -- shown from an hour before a confirmed
/// booking until it starts, until the diner answers. "I'm coming" tells
/// the venue (booki-partner shows it on the booking); "Cancel booking"
/// frees the table after a confirmation, since that can't be undone.
class _ArrivalPrompt extends ConsumerStatefulWidget {
  final BookingWithDetails booking;

  const _ArrivalPrompt({required this.booking});

  @override
  ConsumerState<_ArrivalPrompt> createState() => _ArrivalPromptState();
}

class _ArrivalPromptState extends ConsumerState<_ArrivalPrompt> {
  // Which answer is in flight (true = coming, false = cancel), if any.
  bool? _sending;

  Future<void> _answer({required bool coming}) async {
    final l10n = AppLocalizations.of(context)!;
    HapticsService.tap();

    if (!coming) {
      final confirmed = await _confirmCancelConfirmedBooking(context);
      if (!confirmed || !mounted) return;
    }

    setState(() => _sending = coming);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .respondToArrivalReminder(
            bookingId: widget.booking.booking.id,
            coming: coming,
          );
      // Either answer makes the pending reminder pointless.
      await NotificationService.cancelBookingReminder(
        widget.booking.booking.id,
      );
      HapticsService.tap();
      // The bookings stream picks up the change over realtime; refresh
      // anyway so the card updates even if that event is slow to arrive.
      ref.invalidate(myBookingsProvider);
    } on AppFailure {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.arrivalAnswerFailedMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final b = widget.booking;
    final busy = _sending != null;

    Widget spinner(Color color) => SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.arrivalPromptTitle(
                    formatTbilisiClock(b.booking.startTime),
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.arrivalPromptBody(b.venueTitle),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PressFeedback(
                  child: OutlinedButton(
                    onPressed: busy ? null : () => _answer(coming: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorScheme.error,
                      side: BorderSide(
                        color: colorScheme.error.withValues(alpha: 0.5),
                      ),
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: _sending == false
                        ? spinner(colorScheme.error)
                        : Text(
                            l10n.arrivalCancelButton,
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
                    onPressed: busy ? null : () => _answer(coming: true),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    icon: _sending == true
                        ? spinner(colorScheme.onPrimary)
                        : const Icon(Icons.directions_walk_rounded, size: 18),
                    label: Text(
                      l10n.arrivalComingButton,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArrivalConfirmedRow extends StatelessWidget {
  const _ArrivalConfirmedRow();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Row(
      children: [
        const Icon(Icons.check_circle_rounded, size: 18, color: Colors.green),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l10n.arrivalConfirmedLabel,
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.green.shade700,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Resolved booking: compact history row
// ---------------------------------------------------------------------------

class _CompactBookingRow extends ConsumerStatefulWidget {
  final BookingWithDetails booking;

  const _CompactBookingRow({required this.booking});

  @override
  ConsumerState<_CompactBookingRow> createState() => _CompactBookingRowState();
}

class _CompactBookingRowState extends ConsumerState<_CompactBookingRow> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final (statusColor, statusLabel) = _statusStyle(l10n, booking.booking);

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticsService.tap();
          setState(() => _expanded = !_expanded);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _VenueThumbnail(
                    imageUrl: booking.venueCoverImageUrl,
                    statusColor: statusColor,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.venueTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          l10n.bookingCardSubtitle(
                            booking.seatName,
                            booking.booking.partySize,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _ExpandChevron(expanded: _expanded),
                ],
              ),
              AnimatedSize(
                duration: _motion(context, 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _expanded
                    ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        // Only fetched once opened -- history can be long,
                        // and most past rows are never expanded.
                        child: _BookingDetails(
                          booking: booking,
                          items: ref
                              .watch(bookingItemsProvider(booking.booking.id))
                              .valueOrNull,
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Leading visual for a history row — the venue's own cover photo where
/// there is one, so a booking reads as "which restaurant" at a glance;
/// falls back to the plain seat icon in the status color when the venue
/// has no photo on file.
class _VenueThumbnail extends StatelessWidget {
  final String? imageUrl;
  final Color statusColor;

  const _VenueThumbnail({required this.imageUrl, required this.statusColor});

  static const double size = 68;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: url != null
          ? Image(
              image: CachedNetworkImageProvider(url),
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return AppShimmer(
                  child: Container(color: statusColor.withValues(alpha: 0.12)),
                );
              },
              errorBuilder: (context, error, stackTrace) =>
                  Icon(Icons.event_seat_outlined, color: statusColor, size: 28),
            )
          : Icon(Icons.event_seat_outlined, color: statusColor, size: 28),
    );
  }
}
