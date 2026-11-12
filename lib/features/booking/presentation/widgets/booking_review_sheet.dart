// lib/features/booking/presentation/widgets/booking_review_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/cart_item.dart';
import '../../data/seat_model.dart';
import '../providers/cart_provider.dart';
import 'seat_detail_sheet.dart' show seatTypeLabel, formatBookingDateTime;
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/tbilisi_time.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// A last-look, receipt-style summary shown right before a seat request
/// actually goes out — venue, where it is, the seat, party size, time,
/// and (if any) the food order riding along with it, ending in a total
/// price. Entered from [SeatDetailSheet]'s "Request this seat" button
/// instead of that button booking immediately, so a diner sees exactly
/// what they're about to send before it's sent.
///
/// This sheet makes no network calls itself — it only reads the venue's
/// cart to show what would be ordered. Returns `true` if the diner tapped
/// "Confirm booking" (the caller then does the actual
/// createBooking/saveBookingItems work), `false`/`null` if they backed
/// out without confirming.
Future<bool?> showBookingReviewSheet(
  BuildContext context, {
  required Seat seat,
  required String? venueTitle,
  required String? venueAddress,
  required int partySize,
  required DateTime? pickedTime,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BookingReviewSheet(
      seat: seat,
      venueTitle: venueTitle,
      venueAddress: venueAddress,
      partySize: partySize,
      pickedTime: pickedTime,
    ),
  );
}

class BookingReviewSheet extends ConsumerWidget {
  final Seat seat;
  final String? venueTitle;
  final String? venueAddress;
  final int partySize;
  final DateTime? pickedTime;

  const BookingReviewSheet({
    super.key,
    required this.seat,
    required this.venueTitle,
    required this.venueAddress,
    required this.partySize,
    required this.pickedTime,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Live, not a one-time read: if the diner backs out of this sheet to
    // add/remove a dish and reopens it, the total here should reflect
    // that, not whatever the cart looked like on first open.
    // A dish that sells out while this receipt is open drops off it,
    // so the diner never confirms an order the venue can't make.
    watchSoldOutDishes(ref, context, seat.venueId);
    final cart = ref.watch(cartProvider(seat.venueId));

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.reviewBookingTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 18),
            if (venueTitle != null) ...[
              _ReviewRow(
                icon: Icons.storefront_outlined,
                title: venueTitle!,
                subtitle: venueAddress,
              ),
              const SizedBox(height: 12),
            ],
            _ReviewRow(
              icon: Icons.event_seat_outlined,
              title: seat.name ?? l10n.seatDefaultName,
              subtitle: [
                l10n.seatCapacityRange(seat.capacityMin, seat.capacityMax),
                if (seat.floor != null) l10n.floorLabel(seat.floor!),
                for (final t in seat.seatType) seatTypeLabel(l10n, t),
              ].join(' · '),
            ),
            const SizedBox(height: 12),
            _ReviewRow(
              icon: Icons.groups_outlined,
              title: l10n.partySizeLabel,
              subtitle: '$partySize',
            ),
            const SizedBox(height: 12),
            _ReviewRow(
              icon: Icons.schedule_outlined,
              title: l10n.whenLabel,
              // pickedTime is a Georgia wall-clock reading (the picker's
              // slot, built from tbilisiNow() -- see seat_detail_sheet.dart
              // and tbilisi_time.dart), not yet a real instant --
              // formatBookingDateTime expects the latter, same as it gets
              // everywhere else it's called (straight off a Booking row).
              subtitle: pickedTime != null
                  ? formatBookingDateTime(
                      l10n,
                      fromTbilisiWallClock(pickedTime!),
                    )
                  : l10n.nowLabel,
            ),
            const SizedBox(height: 20),
            Divider(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
            const SizedBox(height: 14),
            Text(
              l10n.reviewFoodOrderLabel,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            if (cart.isEmpty)
              Text(
                l10n.reviewNoFoodAddedMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final item in cart)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.quantity}× ${item.dish.nameIn(Localizations.localeOf(context).languageCode)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n.priceGel(item.lineTotal.toStringAsFixed(2)),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.orderTotalLabel, style: theme.textTheme.titleSmall),
                Text(
                  l10n.priceGel(cart.totalPrice.toStringAsFixed(2)),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: PressFeedback(
                    child: OutlinedButton(
                      onPressed: () {
                        HapticsService.tap();
                        Navigator.of(context).pop(false);
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      child: Text(l10n.reviewBackButton),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PressFeedback(
                    child: FilledButton(
                      onPressed: () {
                        HapticsService.tap();
                        Navigator.of(context).pop(true);
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      child: Text(l10n.confirmBookingButton),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One icon + title/subtitle fact row — same shape repeated for venue,
/// seat, party size, and time so the review sheet reads as one consistent
/// list rather than four differently-styled bits of text.
class _ReviewRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;

  const _ReviewRow({required this.icon, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
