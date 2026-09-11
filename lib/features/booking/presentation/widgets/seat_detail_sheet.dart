// lib/features/booking/presentation/widgets/seat_detail_sheet.dart
//
// Shared seat-booking UI: the bottom sheet that shows a seat's details and
// lets the user pick a party size/time and confirm a booking request, plus
// the small helpers/status widgets around it. Used both by the venue's own
// [BookingScreen] (tapping a seat tile) and by the AI chat's suggested-seat
// card (see suggested_seat_card.dart) — same booking flow either way, just
// a different entry point into it.
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_item_model.dart';
import '../../data/booking_model.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../providers/cart_provider.dart';
import 'booking_review_sheet.dart';
import 'food_order_sheet.dart';
import '../../../venues/presentation/providers/venue_detail_provider.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../core/utils/booking_window.dart';
import '../../../../core/utils/tbilisi_time.dart';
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
  // dt comes straight from Booking.fromJson's DateTime.parse of a
  // timestamptz column -- a UTC instant. Every venue here is in Georgia,
  // so this reads it in Georgia's own time (see tbilisi_time.dart), not
  // whatever timezone the viewing device happens to be set to --
  // otherwise this and booki-partner's own Asia/Tbilisi-anchored display
  // would disagree by that device's offset from Georgia.
  final tbilisi = toTbilisi(dt);
  final now = toTbilisi(DateTime.now());
  final isToday =
      tbilisi.year == now.year &&
      tbilisi.month == now.month &&
      tbilisi.day == now.day;
  final time = formatTbilisiClock(dt);
  return isToday
      ? l10n.todayAt(time)
      : '${tbilisi.month}/${tbilisi.day} $time';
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
/// [initialTimeOfDay] ("HH:MM", 24-hour, device-local) similarly carries
/// over a same-day time the diner mentioned in chat (e.g. "around 8") —
/// once the venue's bookable slots for today are known, the picker jumps to
/// whichever one lands closest to it. Booking stays same-day only either
/// way (see booking_window.dart), so this can only ever nudge which slot
/// today starts selected, never smuggle in a future date.
void showSeatDetailSheet(
  BuildContext context, {
  required Seat seat,
  BookingWithDetails? existingBooking,
  required void Function(Booking booking, String seatName) onBooked,
  int? initialPartySize,
  String? initialTimeOfDay,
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
      initialTimeOfDay: initialTimeOfDay,
    ),
  );
}

class SeatDetailSheet extends ConsumerStatefulWidget {
  final Seat seat;
  final BookingWithDetails? existingBooking;
  final void Function(Booking booking, String seatName) onBooked;
  final int? initialPartySize;
  final String? initialTimeOfDay;

  const SeatDetailSheet({
    super.key,
    required this.seat,
    this.existingBooking,
    required this.onBooked,
    this.initialPartySize,
    this.initialTimeOfDay,
  });

  @override
  ConsumerState<SeatDetailSheet> createState() => _SeatDetailSheetState();
}

class _SeatDetailSheetState extends ConsumerState<SeatDetailSheet> {
  late int _partySize;
  DateTime? _pickedTime;
  bool _submitting = false;
  String? _error;
  // Guards the initialTimeOfDay auto-select below so it only ever fires
  // once — otherwise every rebuild after the venue's hours load would keep
  // snapping the wheel back, undoing a time the diner had since picked by
  // hand.
  bool _appliedInitialTime = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPartySize;
    _partySize = (initial != null && initial >= widget.seat.capacityMin)
        ? initial
        : widget.seat.capacityMin;
  }

  /// Once today's bookable slots are known (needs the venue's hours, hence
  /// this living in a listener rather than initState), jumps the time
  /// picker to whichever slot lands closest to [widget.initialTimeOfDay] —
  /// a same-day time the diner mentioned in chat. Does nothing if there's
  /// no such time, it's already been applied once, the diner has since
  /// picked a time themselves, or no slots are bookable at all today.
  void _applyInitialTimeIfNeeded(BookingWindow window) {
    if (_appliedInitialTime) return;
    final requested = widget.initialTimeOfDay;
    if (requested == null || widget.existingBooking != null ||
        !widget.seat.isAvailable) {
      _appliedInitialTime = true;
      return;
    }
    _appliedInitialTime = true;
    final parts = requested.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (hour == null || minute == null) return;

    final slots = bookableTimeSlots(window, now: DateTime.now());
    final nearest = nearestSlotToTimeOfDay(
      slots,
      hour: hour,
      minute: minute,
      now: DateTime.now(),
    );
    if (nearest == null) return;
    if (_pickedTime == null) {
      // Deferred a frame: this runs from within build() (_buildBookingForm
      // calls it once the venue's hours resolve slots), and setState isn't
      // allowed mid-build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _pickedTime = nearest);
      });
    }
  }

  void _selectTime(DateTime? time) {
    HapticsService.tap();
    setState(() => _pickedTime = time);
  }

  /// Shows the receipt-style review sheet before actually sending the
  /// request -- venue/seat/party-size/time plus whatever's in the cart,
  /// ending in a total. Only calls through to [_confirm] (the actual
  /// createBooking/saveBookingItems work) if the diner confirms there;
  /// backing out of the review leaves the form exactly as it was.
  Future<void> _openReview(String? venueTitle, String? venueAddress) async {
    HapticsService.tap();
    final confirmed = await showBookingReviewSheet(
      context,
      seat: widget.seat,
      venueTitle: venueTitle,
      venueAddress: venueAddress,
      partySize: _partySize,
      pickedTime: _pickedTime,
    );
    if (confirmed == true) await _confirm();
  }

  /// Actually sends the booking request. Only reachable now via
  /// [_openReview] confirming -- the "Confirm booking" tap inside that
  /// sheet already gives its own haptic, so this doesn't repeat one.
  Future<void> _confirm() async {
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
      // Whatever's sitting in this venue's cart (added via the "Add food
      // to your booking?" prompt below) rides along with the seat request
      // it was built for, then the cart's cleared so it doesn't linger
      // and get attached to some later, unrelated booking at this venue.
      // Run in its own try even though it's logically part of the same
      // step: the seat request has already succeeded by this point, so a
      // food-order save failure shouldn't read as the whole booking
      // having failed. The cart is deliberately left untouched on
      // failure (not cleared) so the order isn't silently lost.
      final cart = ref.read(cartProvider(widget.seat.venueId));
      if (cart.isNotEmpty) {
        try {
          await repo.saveBookingItems(
            bookingId: booking.id,
            venueId: widget.seat.venueId,
            items: cart,
          );
          ref.read(cartProvider(widget.seat.venueId).notifier).clear();
        } catch (_) {
          // Swallowed on purpose -- see comment above.
        }
      }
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
              _SeatUnavailableNotice(seat: seat)
            else
              _buildBookingSection(context, l10n, seat),
          ],
        ),
      ),
    );
  }

  /// Booking is same-day only, and closes off entirely a fixed window
  /// before the venue's actual closing time (see booking_window.dart) —
  /// this reads today's hours off the venue and decides between the
  /// normal booking form and a "closed for today" notice. A transient
  /// hours-fetch failure falls back to allowing an immediate ("Now")
  /// booking rather than blocking outright, since the overlap check in
  /// createBooking is still the real backstop either way.
  Widget _buildBookingSection(
    BuildContext context,
    AppLocalizations l10n,
    Seat seat,
  ) {
    final venueDetailAsync = ref.watch(venueDetailProvider(seat.venueId));
    return venueDetailAsync.when(
      data: (venueDetail) => _buildBookingForm(
        context,
        l10n,
        window: computeBookingWindow(
          now: DateTime.now(),
          todayIsClosed: venueDetail.todayIsClosed,
          todayOpenTime: venueDetail.todayOpenTime,
          todayCloseTime: venueDetail.todayCloseTime,
        ),
        venueTitle: venueDetail.title,
        // The review sheet's "where" line -- prefer the street address,
        // fall back to just the district when a venue hasn't set one.
        venueAddress: venueDetail.addressLine ?? venueDetail.districtName,
      ),
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => _buildBookingForm(
        context,
        l10n,
        window: const BookingWindow(canBookNow: true),
        venueTitle: null,
        venueAddress: null,
      ),
    );
  }

  Widget _buildBookingForm(
    BuildContext context,
    AppLocalizations l10n, {
    required BookingWindow window,
    required String? venueTitle,
    required String? venueAddress,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!window.canBookNow) {
      final closing = window.closingTime;
      final subtitle = venueTitle == null
          ? null
          : (closing == null
                ? l10n.bookingClosedAllDaySubtitle(venueTitle)
                : l10n.bookingClosedTooCloseSubtitle(
                    venueTitle,
                    _formatClock(closing),
                  ));
      return _BookingClosedNotice(
        title: l10n.bookingClosedTodayTitle,
        subtitle: subtitle,
      );
    }

    final slots = bookableTimeSlots(window, now: DateTime.now());
    _applyInitialTimeIfNeeded(window);

    // This seat's whole schedule (every other pending/confirmed booking on
    // it) -- drives both the pending-request heads-up below and, more
    // load-bearing, which of the wheel's time slots are actually pickable
    // (see isTimeAvailable and _TimeSlotPicker).
    final seatWindowEntries =
        ref
            .watch(seatBookingWindowsProvider(widget.seat.venueId))
            .valueOrNull?[widget.seat.id] ??
        const <SeatBookingWindow>[];
    final hasPendingRequest = seatWindowEntries.any(
      (w) => w.status == 'pending',
    );
    final seatWindows = seatWindowEntries
        .map((w) => (w.start, w.end))
        .toList();
    bool isTimeAvailable(DateTime? time) =>
        isBookingSlotAvailable(time ?? DateTime.now(), seatWindows);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasPendingRequest) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.hourglass_top_outlined,
                  size: 16,
                  color: Colors.amber.shade800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.seatPendingNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(l10n.partySizeLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              onPressed: _partySize > 1
                  ? () => setState(() => _partySize--)
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('$_partySize', style: theme.textTheme.titleMedium),
            IconButton(
              onPressed: () => setState(() => _partySize++),
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.whenLabel, style: theme.textTheme.titleSmall),
        // Stacked under the label (not alongside it) — the caption alone
        // can run long, especially in Georgian, and this is the one place
        // in the sheet with no room to spare for a Row to overflow into.
        if (window.latestStartTime != null) ...[
          const SizedBox(height: 2),
          Text(
            l10n.bookingWindowCaption(_formatClock(window.latestStartTime!)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 10),
        _TimeSlotPicker(
          slots: slots,
          selected: _pickedTime,
          onSelect: _selectTime,
          isAvailable: isTimeAvailable,
        ),
        const SizedBox(height: 20),
        Text(l10n.addFoodToBookingLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 10),
        FoodOrderPrompt(
          venueId: widget.seat.venueId,
          venueTitle: venueTitle ?? l10n.seatDefaultName,
        ),
        if (!isTimeAvailable(_pickedTime)) ...[
          const SizedBox(height: 12),
          Text(
            l10n.seatSlotUnavailableMessage,
            style: TextStyle(color: colorScheme.error),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: colorScheme.error)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: (_submitting || !isTimeAvailable(_pickedTime))
              ? null
              : () => _openReview(venueTitle, venueAddress),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
          ),
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(l10n.requestThisSeatButton),
        ),
      ],
    );
  }
}

String _formatClock(DateTime dt) =>
    '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

/// A spinning wheel of bookable times — "Now" plus every clean
/// clock-time slot (30-minute steps) up to the venue's cutoff (see
/// booking_window.dart). Every option here is valid by construction, so
/// there's no way to land on a time that's a future date, past closing,
/// or inside the pre-close buffer — same idea as an iOS time wheel, just
/// pre-filtered to only the slots this booking is allowed to use.
class _TimeSlotPicker extends StatefulWidget {
  final List<DateTime> slots;
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelect;
  /// Whether a slot (null = "Now") is actually pickable given the seat's
  /// existing schedule -- see isBookingSlotAvailable. An unavailable slot
  /// still scrolls into view like any other (so a diner can see what's
  /// taken), it just shows "Reserved" instead of its time and never
  /// becomes the effective selection the Request button will accept.
  final bool Function(DateTime? time) isAvailable;

  const _TimeSlotPicker({
    required this.slots,
    required this.selected,
    required this.onSelect,
    required this.isAvailable,
  });

  @override
  State<_TimeSlotPicker> createState() => _TimeSlotPickerState();
}

class _TimeSlotPickerState extends State<_TimeSlotPicker> {
  static const _itemExtent = 40.0;

  late FixedExtentScrollController _controller;
  late int _selectedIndex;

  /// Index 0 is always "Now"; index i+1 is widget.slots[i].
  int _indexOf(DateTime? time) {
    if (time == null) return 0;
    final i = widget.slots.indexWhere((s) => s.isAtSameMomentAs(time));
    return i == -1 ? 0 : i + 1;
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _indexOf(widget.selected);
    _controller = FixedExtentScrollController(initialItem: _selectedIndex);
  }

  @override
  void didUpdateWidget(covariant _TimeSlotPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The slot list shifts as real time passes (e.g. the sheet stays open
    // across a 30-minute boundary) — keep the wheel lined up with
    // whatever's actually selected rather than silently drifting.
    final target = _indexOf(widget.selected);
    if (target != _selectedIndex) {
      _selectedIndex = target;
      if (_controller.hasClients) _controller.jumpToItem(target);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final times = <DateTime?>[null, ...widget.slots];
    final labels = [
      for (final time in times)
        widget.isAvailable(time)
            ? (time == null ? l10n.nowLabel : _formatClock(time))
            : l10n.seatReservedSlotLabel,
    ];

    return Container(
      height: 160,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The highlighted center band, drawn first so the wheel's own
          // fade gradient still shows through above/below it.
          IgnorePointer(
            child: Container(
              height: _itemExtent,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          CupertinoPicker(
            scrollController: _controller,
            itemExtent: _itemExtent,
            diameterRatio: 1.5,
            backgroundColor: Colors.transparent,
            selectionOverlay: const SizedBox.shrink(),
            onSelectedItemChanged: (index) {
              HapticsService.tap();
              setState(() => _selectedIndex = index);
              widget.onSelect(index == 0 ? null : widget.slots[index - 1]);
            },
            children: [
              for (final (i, label) in labels.indexed)
                Center(
                  child: Text(
                    label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: !widget.isAvailable(times[i])
                          ? colorScheme.error.withValues(alpha: 0.6)
                          : i == _selectedIndex
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                      fontWeight: i == _selectedIndex
                          ? FontWeight.w700
                          : FontWeight.w400,
                      fontStyle: !widget.isAvailable(times[i])
                          ? FontStyle.italic
                          : FontStyle.normal,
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

/// Shown instead of the booking form once the venue is past its
/// same-day booking cutoff (closed all day, or too close to/after
/// closing) — same visual language as the app's other "nothing here,
/// here's why" notices.
class _BookingClosedNotice extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _BookingClosedNotice({required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_outlined,
                color: colorScheme.error,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shown instead of the booking form for a seat someone else already has
/// (reserved/occupied/blocked). For "reserved" specifically, this lists
/// *when* it's taken -- every upcoming pending/confirmed window on the
/// seat, from the same schedule data the time picker itself uses to grey
/// out slots -- deliberately never *who* has it. The DB-level source
/// (get_seat_booking_windows) only ever exposes seat/status/time in the
/// first place, so there's no name to accidentally leak here even if this
/// widget wanted to show one. Falls back to the plain generic message for
/// occupied/blocked (no time window to show) and for a seat marked booked
/// manually by staff (no `bookings` row behind it at all, so no window
/// either).
class _SeatUnavailableNotice extends ConsumerWidget {
  final Seat seat;

  const _SeatUnavailableNotice({required this.seat});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    List<SeatBookingWindow> windows = const [];
    if (seat.status == 'reserved') {
      windows =
          ref.watch(seatBookingWindowsProvider(seat.venueId)).valueOrNull?[seat.id] ??
          const [];
    }

    if (windows.isEmpty) {
      return Text(
        l10n.seatUnavailableMessage(seatStatusLabel(l10n, seat.status)),
        style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.error),
      );
    }

    final sorted = [...windows]..sort((a, b) => a.start.compareTo(b.start));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.seatReservedTimesTitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.error,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final window in sorted)
              Chip(
                // window.start/end are real UTC instants (see
                // BookingRepository.fetchSeatBookingWindows) -- shown in
                // Georgia time, matching booki-partner, not _formatClock
                // (used elsewhere in this file only for the time picker's
                // own device-local wall-clock slots).
                label: Text(
                  '${formatTbilisiClock(window.start)}–${formatTbilisiClock(window.end)}',
                ),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
          ],
        ),
      ],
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
    try {
      await ref
          .read(bookingRepositoryProvider)
          .deleteBooking(booking.booking.id);
      if (context.mounted) Navigator.of(context).pop();
    } catch (_) {
      // Previously unhandled -- a failed delete (RLS refusal, network
      // blip) left this button looking like it silently did nothing,
      // since nothing here surfaced the error. Now it at least says so
      // instead of leaving the sheet open with no feedback at all.
      if (context.mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.cancelBookingFailedMessage)));
      }
    }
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
          OrderedFoodSummary(bookingId: booking.booking.id, color: color),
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

/// Read-only "🍽 N dish(es) · total" line shown under a booking's own
/// status card once it has a food order attached (see
/// BookingRepository.saveBookingItems, written right after the booking is
/// created if the diner used "Add food to your booking?"). Silent
/// (SizedBox.shrink) whenever there's nothing to show -- no order, still
/// loading, or the fetch failed -- since this is a bonus detail on top of
/// the booking status, never something worth its own error state.
class OrderedFoodSummary extends ConsumerWidget {
  final String bookingId;
  final Color color;

  const OrderedFoodSummary({
    super.key,
    required this.bookingId,
    required this.color,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final itemsAsync = ref.watch(bookingItemsProvider(bookingId));
    final items = itemsAsync.valueOrNull ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.restaurant_menu_outlined, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              l10n.orderedDishesSummary(
                items.totalQuantity,
                items.totalPrice.toStringAsFixed(2),
              ),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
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

  /// Called once the booking is actually deleted -- lets a caller that
  /// tracks "the booking I just made" as its own local state (booking
  /// screen's `_activeBookingId`, the AI chat's suggested-seat card's
  /// `_bookingId`) clear that state back to null. Without this, cancelling
  /// from here left that state pointing at a now-deleted booking: the
  /// stream behind it emits null so this banner still correctly
  /// disappears, but the AI chat card in particular had nothing left to
  /// fall back to (its booking-buttons row only shows when the id is
  /// null), so the whole card just went blank with no way to tell the
  /// cancel had actually gone through.
  final VoidCallback? onCancelled;

  const BookingStatusBanner({
    super.key,
    required this.bookingId,
    this.seatName,
    this.onCancelled,
  });

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmCancelBookingRequest(context);
    if (!confirmed) return;
    HapticsService.tap();
    try {
      await ref.read(bookingRepositoryProvider).deleteBooking(bookingId);
      onCancelled?.call();
    } catch (_) {
      // See the matching comment on _YourBookingCard._cancel -- same
      // previously-silent failure, same fix.
      if (context.mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.cancelBookingFailedMessage)));
      }
    }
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
              OrderedFoodSummary(bookingId: bookingId, color: color),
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
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}
