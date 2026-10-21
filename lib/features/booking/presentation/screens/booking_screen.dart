// lib/features/booking/presentation/screens/booking_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../widgets/seat_detail_sheet.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/tbilisi_time.dart';
import '../../../../core/widgets/filter_chips.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../core/widgets/load_error_view.dart';

class BookingScreen extends ConsumerStatefulWidget {
  final String venueId;
  final String venueTitle;

  const BookingScreen({
    super.key,
    required this.venueId,
    required this.venueTitle,
  });

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

// Display order for the seat-type filter row — outdoor first since it's
// the most commonly asked-about feature, standard next since it's the
// most common seat, the rest after. Matches the full public.seat_type
// enum in the database (seats.seat_type).
const _seatTypeDisplayOrder = [
  'outdoor',
  'standard',
  'window',
  'tv',
  'private_room',
  'bar_counter',
];

class _BookingScreenState extends ConsumerState<BookingScreen> {
  String? _activeBookingId;
  String? _activeBookingSeatName;
  String? _lastKnownStatus;

  // Empty = no filter applied (show everything). Otherwise a seat shows if
  // it has ANY of the selected types (e.g. "outdoor" OR "window").
  final Set<String> _selectedSeatTypes = {};

  void _openSeatDetail(Seat seat) {
    HapticsService.tap();
    final myBookings = ref.read(myBookingsProvider).valueOrNull ?? const [];
    BookingWithDetails? existing;
    for (final b in myBookings) {
      // Expired/declined bookings don't block re-booking the same seat —
      // but a still-pending request (awaiting the venue's response) does.
      if (b.booking.seatId == seat.id && !b.booking.isResolved) {
        existing = b;
        break;
      }
    }
    showSeatDetailSheet(
      context,
      seat: seat,
      existingBooking: existing,
      onBooked: (booking, seatName) {
        setState(() {
          _activeBookingId = booking.id;
          _activeBookingSeatName = seatName;
          _lastKnownStatus = booking.status;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final seatsAsync = ref.watch(bookableSeatsProvider(widget.venueId));
    // Watched (not just read in _openSeatDetail) so both that lookup and
    // the seat grid's "reserved by you" overlay below stay live as bookings
    // change — e.g. right after you request a seat, or if it gets declined.
    final myBookings = ref.watch(myBookingsProvider).valueOrNull ?? const [];
    final myBookingsBySeatId = <String, Booking>{
      for (final b in myBookings)
        if (b.booking.venueId == widget.venueId && !b.booking.isResolved)
          b.booking.seatId: b.booking,
    };
    // Other diners' in-flight requests -- see seatBookingWindowsProvider.
    // Shown on a seat tile so nobody wastes their own request on a seat
    // that's already spoken for, even though it still reads as
    // "available" (only a *confirmed* booking flips a seat's own status).
    // Reduced to just the pending windows' soonest start per seat --
    // confirmed ones already show through the seat's own status/color, so
    // this badge stays scoped to the one thing that status can't reflect.
    final allWindowsBySeatId =
        ref.watch(seatBookingWindowsProvider(widget.venueId)).valueOrNull ??
        const <String, List<SeatBookingWindow>>{};
    final pendingWindowsBySeatId = <String, DateTime>{
      for (final entry in allWindowsBySeatId.entries)
        if (entry.value.any((w) => w.status == 'pending'))
          entry.key: entry.value
              .where((w) => w.status == 'pending')
              .map((w) => w.start)
              .reduce((a, b) => a.isBefore(b) ? a : b),
    };

    if (_activeBookingId != null) {
      ref.listen(bookingStatusProvider(_activeBookingId!), (previous, next) {
        next.whenData((booking) {
          if (booking != null && booking.status != _lastKnownStatus) {
            _lastKnownStatus = booking.status;
            HapticsService.tap();
          }
        });
      });
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingScreenTitle(widget.venueTitle))),
      body: Column(
        children: [
          if (_activeBookingId != null)
            BookingStatusBanner(
              bookingId: _activeBookingId!,
              seatName: _activeBookingSeatName,
              venueTitle: widget.venueTitle,
              onCancelled: () => setState(() {
                _activeBookingId = null;
                _activeBookingSeatName = null;
                _lastKnownStatus = null;
              }),
            ),
          Expanded(
            child: seatsAsync.when(
              data: (seats) {
                if (seats.isEmpty) {
                  return Center(child: Text(l10n.noBookableSeatsYet));
                }
                final availableTypes = _seatTypeDisplayOrder
                    .where((t) => seats.any((s) => s.seatType.contains(t)))
                    .toList();
                final filteredSeats = _selectedSeatTypes.isEmpty
                    ? seats
                    : seats
                          .where(
                            (s) => s.seatType.any(_selectedSeatTypes.contains),
                          )
                          .toList();
                return Column(
                  // Explicit start — without it, an unbounded-looking
                  // horizontal scroller inside this Column can still end
                  // up cross-axis-centered as a block on some layouts,
                  // pulling "Filter by seating" and its chip row away
                  // from the screen's left edge instead of lining up with
                  // it.
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (availableTypes.isNotEmpty)
                      _SeatTypeFilterBar(
                        availableTypes: availableTypes,
                        selectedTypes: _selectedSeatTypes,
                        onToggle: (type) => setState(() {
                          HapticsService.tap();
                          if (!_selectedSeatTypes.remove(type)) {
                            _selectedSeatTypes.add(type);
                          }
                        }),
                        onClear: () => setState(() {
                          HapticsService.tap();
                          _selectedSeatTypes.clear();
                        }),
                      ),
                    Expanded(
                      child: filteredSeats.isEmpty
                          ? Center(child: Text(l10n.noSeatsMatchFilterMessage))
                          : _SeatGrid(
                              seats: filteredSeats,
                              onTap: _openSeatDetail,
                              myBookingsBySeatId: myBookingsBySeatId,
                              pendingWindowsBySeatId: pendingWindowsBySeatId,
                            ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => LoadErrorView(
                error: err,
                onRetry: () =>
                    ref.invalidate(bookableSeatsProvider(widget.venueId)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeatGroup {
  final String key;
  // null means this is the leftover "no floor set" bucket.
  final String? floorNumber;
  final bool showHeader;
  final List<Seat> indoor;
  final List<Seat> outdoor;

  _SeatGroup({
    required this.key,
    this.floorNumber,
    required this.showHeader,
    required this.indoor,
    required this.outdoor,
  });
}

class _SeatGrid extends StatelessWidget {
  final List<Seat> seats;
  final ValueChanged<Seat> onTap;
  final Map<String, Booking> myBookingsBySeatId;
  final Map<String, DateTime> pendingWindowsBySeatId;

  const _SeatGrid({
    required this.seats,
    required this.onTap,
    required this.myBookingsBySeatId,
    required this.pendingWindowsBySeatId,
  });

  List<_SeatGroup> _groupSeats() {
    final byFloor = <String, List<Seat>>{};
    for (final seat in seats) {
      final trimmed = seat.floor?.trim();
      final key = (trimmed != null && trimmed.isNotEmpty)
          ? trimmed
          : 'unassigned';
      byFloor.putIfAbsent(key, () => []).add(seat);
    }
    final floorKeys = byFloor.keys.where((k) => k != 'unassigned').toList()
      ..sort();

    final groups = <_SeatGroup>[];
    void pushGroup(
      String key,
      String? floorNumber,
      bool showHeader,
      List<Seat> list,
    ) {
      final outdoor = list.where((s) => s.isOutdoor).toList();
      final indoor = list.where((s) => !s.isOutdoor).toList();
      if (indoor.isEmpty && outdoor.isEmpty) return;
      groups.add(
        _SeatGroup(
          key: key,
          floorNumber: floorNumber,
          showHeader: showHeader,
          indoor: indoor,
          outdoor: outdoor,
        ),
      );
    }

    for (final key in floorKeys) {
      pushGroup(key, key, true, byFloor[key]!);
    }
    final unassigned = byFloor['unassigned'];
    if (unassigned != null && unassigned.isNotEmpty) {
      pushGroup('unassigned', null, floorKeys.isNotEmpty, unassigned);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final groups = _groupSeats();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final group in groups) ...[
          if (group.showHeader)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 8),
              child: Text(
                group.floorNumber != null
                    ? l10n.floorLabel(group.floorNumber!)
                    : l10n.otherFloorLabel,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          if (group.indoor.isNotEmpty)
            _SeatTiles(
              seats: group.indoor,
              onTap: onTap,
              myBookingsBySeatId: myBookingsBySeatId,
              pendingWindowsBySeatId: pendingWindowsBySeatId,
            ),
          if (group.outdoor.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.outdoorLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            _SeatTiles(
              seats: group.outdoor,
              onTap: onTap,
              myBookingsBySeatId: myBookingsBySeatId,
              pendingWindowsBySeatId: pendingWindowsBySeatId,
            ),
          ],
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

/// Filter row for seats.seat_type (outdoor, standard, window, tv,
/// private_room, bar_counter — see the public.seat_type enum). Only shows
/// chips for types actually present among this venue's seats, so a venue
/// with no outdoor tables doesn't show an "Outdoor" chip that always
/// yields nothing.
class _SeatTypeFilterBar extends StatelessWidget {
  final List<String> availableTypes;
  final Set<String> selectedTypes;
  final ValueChanged<String> onToggle;
  final VoidCallback onClear;

  const _SeatTypeFilterBar({
    required this.availableTypes,
    required this.selectedTypes,
    required this.onToggle,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.filterBySeatingLabel,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          // Wrap, not a horizontally-scrolling Row — matches every other
          // filter chip row in the app (restaurant/gaming-hub filter
          // sheets) and guarantees the chips stay pinned flush to the
          // left edge under the label above, wrapping to a second line
          // instead of scrolling off if there are more than fit.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterOptionChip(
                label: l10n.seatFilterAllOption,
                selected: selectedTypes.isEmpty,
                onTap: onClear,
              ),
              for (final type in availableTypes)
                FilterOptionChip(
                  label: seatTypeLabel(l10n, type),
                  selected: selectedTypes.contains(type),
                  onTap: () => onToggle(type),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SeatTiles extends StatelessWidget {
  final List<Seat> seats;
  final ValueChanged<Seat> onTap;
  final Map<String, Booking> myBookingsBySeatId;
  final Map<String, DateTime> pendingWindowsBySeatId;

  const _SeatTiles({
    required this.seats,
    required this.onTap,
    required this.myBookingsBySeatId,
    required this.pendingWindowsBySeatId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: seats.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      itemBuilder: (context, index) {
        final seat = seats[index];
        final myBooking = myBookingsBySeatId[seat.id];
        // A pending/confirmed request of your own takes over the tile's
        // whole look — right here in the grid, not just inside the sheet —
        // so it reads as "yours" at a glance instead of just "available" /
        // "occupied" from the venue's perspective.
        final isMine = myBooking != null;
        // Someone else's in-flight request for this seat -- only worth
        // flagging while the seat still otherwise reads as available
        // (once it's actually confirmed/reserved that's already the
        // stronger, more definite signal).
        final pendingWindow = !isMine ? pendingWindowsBySeatId[seat.id] : null;
        final showPending = pendingWindow != null && seat.isAvailable;
        // A "reserved" seat can now still carry an open gap somewhere in
        // its day (see the turnover rule in booking_window.dart) --
        // tapping through always opens the real picker regardless, but
        // without some hint here "Booked" alone reads as a dead end and
        // nobody bothers tapping to actually check.
        final showMaybeStillBookable = !isMine && seat.status == 'reserved';
        final color = isMine
            ? _myBookingColor(myBooking.status)
            : showPending
            ? Colors.amber.shade700
            : _statusColor(seat.status);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onTap(seat),
          child: Stack(
            children: [
              // Stack loosens constraints for non-positioned children, so
              // without pinning this explicitly to the stack's full bounds
              // it shrink-wraps to the text's width while still stretching
              // to fill the available height — square becomes tall-and-
              // narrow. Positioned.fill forces it back to the tile's actual
              // square size (fixed by the grid's childAspectRatio: 1).
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: color.withValues(alpha: isMine ? 1 : 0.5),
                      width: isMine ? 2 : 1,
                    ),
                    color: color.withValues(alpha: isMine ? 0.16 : 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        seat.name ?? l10n.seatDefaultName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isMine
                            ? l10n.reservedByYouLabel
                            : showPending
                            ? l10n.seatPendingLabel(
                                formatTbilisiClock(pendingWindow),
                              )
                            : seatStatusLabel(l10n, seat.status),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMine || showPending ? 9 : 10,
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l10n.seatCapacityRange(
                          seat.capacityMin,
                          seat.capacityMax,
                        ),
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
              if (isMine)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.bookmark,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              if (showMaybeStillBookable)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Tooltip(
                    message: l10n.seatMaybeStillBookableHint,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.event_available_outlined,
                        size: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Matches the pending=orange/confirmed=green convention already used by
/// [BookingStatusBanner] (see seat_detail_sheet.dart).
Color _myBookingColor(String status) =>
    status == 'confirmed' ? Colors.green : Colors.orange;

Color _statusColor(String status) {
  switch (status) {
    case 'available':
      return Colors.green;
    case 'reserved':
      return Colors.blue;
    case 'occupied':
      return Colors.orange;
    case 'out_of_service':
      return Colors.grey;
    default:
      return Colors.grey;
  }
}
