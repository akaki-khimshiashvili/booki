// lib/features/booking/presentation/widgets/booking_card.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import '../screens/booking_screen.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/shimmer_box.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// One booking row — venue, seat, party size, and a status chip. Swipeable
/// to remove for anything that isn't a currently-active reservation (see
/// [Booking.isDeletable]); active ones can't be dismissed since the venue
/// is actively honoring them. Shared between the home screen and the
/// dedicated Bookings tab so a booking looks identical wherever it shows.
class BookingCard extends ConsumerWidget {
  final BookingWithDetails booking;

  const BookingCard({super.key, required this.booking});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _CardContent(booking: booking);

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
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmRemove(context, booking.booking),
      onDismissed: (_) {
        HapticsService.tap();
        ref.read(bookingRepositoryProvider).deleteBooking(booking.booking.id);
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

class _CardContent extends StatelessWidget {
  final BookingWithDetails booking;

  const _CardContent({required this.booking});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final b = booking.booking;
    final (Color statusColor, String statusLabel) = switch (b) {
      _ when b.isDeclined => (Colors.red, l10n.bookingStatusDeclined),
      _ when b.isCompleted => (Colors.grey, l10n.bookingStatusCompleted),
      _ when b.isExpired => (Colors.grey, l10n.bookingStatusExpired),
      _ when b.isConfirmed => (Colors.green, l10n.bookingStatusConfirmed),
      _ => (Colors.orange, l10n.bookingStatusPending),
    };

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookingScreen(
              venueId: booking.booking.venueId,
              venueTitle: booking.venueTitle,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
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
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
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
            ],
          ),
        ),
      ),
    );
  }
}

/// Leading visual for a booking row — the venue's own cover photo where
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
          ? Image.network(
              url,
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
