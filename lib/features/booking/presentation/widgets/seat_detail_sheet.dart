// lib/features/booking/presentation/widgets/seat_detail_sheet.dart
//
// Shared seat-booking UI: the bottom sheet that shows a seat's details and
// lets the user pick a party size/time and confirm a booking request, plus
// the small helpers/status widgets around it. Used both by the venue's own
// [BookingScreen] (tapping a seat tile) and by the AI chat's suggested-seat
// card (see suggested_seat_card.dart) — same booking flow either way, just
// a different entry point into it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Localizes a seats.seat_type value (see public.seat_type enum) — used by
/// both the seating filter bar and the seat-detail sheet's type chips, so
/// switching languages stays consistent everywhere a seat type is shown.
/// Falls back to [formatEnumLabel] for any value not in the enum yet.
String seatTypeLabel(AppLocalizations l10n, String type) {
  switch (type) {
    case 'outdoor':
      return l10n.outdoorLabel;
    case 'standard':
      return l10n.seatTypeIndoor;
    case 'window':
      return l10n.seatTypeWindow;
    case 'tv':
      return l10n.seatTypeTv;
    case 'private_room':
      return l10n.seatTypePrivateRoom;
    case 'bar_counter':
      return l10n.seatTypeBarCounter;
    default:
      return formatEnumLabel(type);
  }
}

String seatStatusLabel(AppLocalizations l10n, String status) {
  switch (status) {
    case 'available':
      return l10n.seatStatusFree;
    case 'reserved':
      return l10n.seatStatusBooked;
    case 'occupied':
      return l10n.seatStatusOccupied;
    case 'out_of_service':
      return l10n.seatStatusBlocked;
    default:
      return status;
  }
}

String formatBookingDateTime(AppLocalizations l10n, DateTime dt) {
  final now = DateTime.now();
  final isToday =
      dt.year == now.year && dt.month == now.month && dt.day == now.day;
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  final time = '$hour:$minute';
  return isToday ? l10n.todayAt(time) : '${dt.month}/${dt.day} $time';
}

/// Same confirm dialog used everywhere a pending request can be withdrawn
/// (My Bookings' swipe-to-cancel, the booking screen's status banner, the
/// seat sheet's "your booking" card) so cancelling reads the same everywhere.
Future<bool> confirmCancelBookingRequest(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.cancelBookingRequestTitle),
      content: Text(l10n.cancelBookingRequestMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.keepItButton),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.cancelRequestButton),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Opens the seat-detail/booking sheet for [seat]. [existingBooking], if the
/// current user already has a pending/confirmed request on this seat, shows
/// that instead of the booking form. [initialPartySize] pre-fills the party
/// size stepper (defaults to the seat's minimum capacity) — used by the AI
/// chat to carry over a party size the diner already mentioned.
void showSeatDetailSheet(
  BuildContext context, {
  required Seat seat,
  BookingWithDetails? existingBooking,
  required void Function(Booking booking, String seatName) onBooked,
  int? initialPartySize,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => SeatDetailSheet(
      seat: seat,
      existingBooking: existingBooking,
      onBooked: onBooked,
      initialPartySize: initialPartySize,
    ),
  );
}

class SeatDetailSheet extends ConsumerStatefulWidget {
  final Seat seat;
  final BookingWithDetails? existingBooking;
  final void Function(Booking booking, String seatName) onBooked;
  final int? initialPartySize;

  const SeatDetailSheet({
    super.key,
    required this.seat,
    this.existingBooking,
    required this.onBooked,
    this.initialPartySize,
  });

  @override
  ConsumerState<SeatDetailSheet> createState() => _SeatDetailSheetState();
}

class _SeatDetailSheetState extends ConsumerState<SeatDetailSheet> {
  late int _partySize;
  DateTime? _pickedTime;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPartySize;
    _partySize = (initial != null && initial >= widget.seat.capacityMin)
        ? initial
        : widget.seat.capacityMin;
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    if (time == null || !mounted) return;
    setState(() {
      _pickedTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _confirm() async {
    HapticsService.tap();
    setState(() {
      _submitting = true;
      _error = null;
    });
    final l10n = AppLocalizations.of(context)!;
    try {
      final repo = ref.read(bookingRepositoryProvider);
      final booking = await repo.createBooking(
        venueId: widget.seat.venueId,
        seatId: widget.seat.id,
        partySize: _partySize,
        startTime: _pickedTime ?? DateTime.now(),
      );
      if (!mounted) return;
      widget.onBooked(booking, widget.seat.name ?? l10n.seatDefaultName);
      Navigator.of(context).pop();
    } on AppFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final seat = widget.seat;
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
              seat.name ?? l10n.seatDefaultName,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.seatCapacityRange(seat.capacityMin, seat.capacityMax) +
                  (seat.floor != null
                      ? ' · ${l10n.floorLabel(seat.floor!)}'
                      : ''),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (seat.seatType.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: seat.seatType
                    .map(
                      (t) => Chip(
                        label: Text(seatTypeLabel(l10n, t)),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )
                    .toList(),
              ),
            ],
            if (seat.description != null && seat.description!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                seat.description!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (widget.existingBooking != null)
              _YourBookingCard(booking: widget.existingBooking!)
            else if (!seat.isAvailable)
              Text(
                l10n.seatUnavailableMessage(seatStatusLabel(l10n, seat.status)),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              )
            else ...[
              Text(
                l10n.partySizeLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: _partySize > 1
                        ? () => setState(() => _partySize--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text(
                    '$_partySize',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  IconButton(
                    onPressed: () => setState(() => _partySize++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.whenLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(l10n.nowLabel),
                    selected: _pickedTime == null,
                    onSelected: (_) => setState(() => _pickedTime = null),
                  ),
                  ChoiceChip(
                    label: Text(
                      _pickedTime == null
                          ? l10n.pickATimeLabel
                          : formatBookingDateTime(l10n, _pickedTime!),
                    ),
                    selected: _pickedTime != null,
                    onSelected: (_) => _pickTime(),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submitting ? null : _confirm,
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.requestThisSeatButton),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown inside the seat-detail sheet instead of the booking form when the
/// current user already has a pending/confirmed booking on this seat —
/// otherwise a seat they booked just looks permanently "unavailable" with
/// no indication it's their own request.
class _YourBookingCard extends ConsumerWidget {
  final BookingWithDetails booking;

  const _YourBookingCard({required this.booking});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmCancelBookingRequest(context);
    if (!confirmed) return;
    HapticsService.tap();
    await ref.read(bookingRepositoryProvider).deleteBooking(booking.booking.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final liveAsync = ref.watch(bookingStatusProvider(booking.booking.id));
    final status = liveAsync.valueOrNull?.status ?? booking.booking.status;
    final (String label, Color color, IconData icon) = switch (status) {
      'confirmed' => (
        l10n.bookingStatusConfirmed,
        Colors.green,
        Icons.check_circle_outline,
      ),
      'cancelled' => (
        l10n.bookingStatusDeclined,
        Colors.red,
        Icons.cancel_outlined,
      ),
      'completed' => (
        l10n.bookingStatusCompleted,
        Colors.grey,
        Icons.check_circle_outline,
      ),
      _ => (
        l10n.bookingStatusPending,
        Colors.orange,
        Icons.hourglass_top_outlined,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.yourBookingTitle,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.yourBookingSubtitle(
                        booking.booking.partySize,
                        formatBookingDateTime(l10n, booking.booking.startTime),
                        label,
                      ),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: color),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (status == 'pending') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _cancel(context, ref),
                style: TextButton.styleFrom(foregroundColor: color),
                child: Text(l10n.cancelRequestButton),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Live status banner for a booking just made through [SeatDetailSheet] —
/// used both by the venue's own booking screen (right after tapping a
/// seat) and by the AI chat's suggested-seat card (right after tapping
/// Book), so "you just booked this" reads the same everywhere.
class BookingStatusBanner extends ConsumerWidget {
  final String bookingId;
  final String? seatName;

  const BookingStatusBanner({
    super.key,
    required this.bookingId,
    this.seatName,
  });

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmCancelBookingRequest(context);
    if (!confirmed) return;
    HapticsService.tap();
    await ref.read(bookingRepositoryProvider).deleteBooking(bookingId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final bookingAsync = ref.watch(bookingStatusProvider(bookingId));
    return bookingAsync.when(
      data: (booking) {
        if (booking == null) return const SizedBox.shrink();
        final seat = seatName ?? l10n.seatDefaultName;
        final (
          String label,
          Color color,
          IconData icon,
        ) = switch (booking.status) {
          'confirmed' => (
            l10n.bookingConfirmedMessage(seat),
            Colors.green,
            Icons.check_circle_outline,
          ),
          'cancelled' => (
            l10n.bookingDeclinedMessage,
            Colors.red,
            Icons.cancel_outlined,
          ),
          'completed' => (
            l10n.bookingCompletedMessage(seat),
            Colors.grey,
            Icons.check_circle_outline,
          ),
          _ => (
            l10n.bookingPendingMessage,
            Colors.orange,
            Icons.hourglass_top_outlined,
          ),
        };
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              // Only while the venue hasn't responded yet — once confirmed
              // it's a locked-in reservation (matches My Bookings' swipe
              // rule, isDeletable = !isActive).
              if (booking.isPending) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _cancel(context, ref),
                    style: TextButton.styleFrom(foregroundColor: color),
                    child: Text(l10n.cancelRequestButton),
                  ),
                ),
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
