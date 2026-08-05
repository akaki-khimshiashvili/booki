// lib/features/booking/presentation/widgets/my_bookings_section.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import '../screens/booking_screen.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Shown on the home screen below the category list — the user's own
/// bookings, live. Always renders the section (title + either the list or
/// an empty-state message) so the home screen never silently drops it.
/// Expired/declined bookings stay visible as a dismissible "draft" until
/// the user swipes them away; active ones can't be swiped.
class MyBookingsSection extends ConsumerWidget {
  const MyBookingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final bookingsAsync = ref.watch(myBookingsProvider);

    return bookingsAsync.when(
      data: (bookings) {
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.yourBookingsSectionTitle,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (bookings.isEmpty)
                _NoBookingsEmptyState(l10n: l10n)
              else
                for (final booking in bookings) ...[
                  _BookingCard(booking: booking),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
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

class _BookingCard extends ConsumerWidget {
  final BookingWithDetails booking;

  const _BookingCard({required this.booking});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _CardContent(booking: booking);

    if (!booking.booking.isDeletable) {
      // Active or still-open — no swipe gesture at all.
      return card;
    }

    return Dismissible(
      key: ValueKey(booking.booking.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        margin: const EdgeInsets.only(bottom: 0),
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
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.event_seat_outlined, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.venueTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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

class _NoBookingsEmptyState extends StatelessWidget {
  final AppLocalizations l10n;

  const _NoBookingsEmptyState({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_seat_outlined,
            size: 28,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.noBookingsYetMessage,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
