// lib/features/booking/presentation/screens/booking_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../../data/seat_model.dart';
import '../providers/booking_provider.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/text_formatting.dart';
import '../../../../l10n/generated/app_localizations.dart';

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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _SeatDetailSheet(
        seat: seat,
        existingBooking: existing,
        onBooked: (booking, seatName) {
          setState(() {
            _activeBookingId = booking.id;
            _activeBookingSeatName = seatName;
            _lastKnownStatus = booking.status;
          });
        },
      ),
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
      appBar: AppBar(
        title: Text(l10n.bookingScreenTitle(widget.venueTitle)),
      ),
      body: Column(
        children: [
          if (_activeBookingId != null)
            _BookingStatusBanner(
              bookingId: _activeBookingId!,
              seatName: _activeBookingSeatName,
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
                          ? Center(
                              child: Text(l10n.noSeatsMatchFilterMessage),
                            )
                          : _SeatGrid(
                              seats: filteredSeats,
                              onTap: _openSeatDetail,
                              myBookingsBySeatId: myBookingsBySeatId,
                            ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text(l10n.failedToLoadSeats(err.toString()))),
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

  const _SeatGrid({
    required this.seats,
    required this.onTap,
    required this.myBookingsBySeatId,
  });

  List<_SeatGroup> _groupSeats() {
    final byFloor = <String, List<Seat>>{};
    for (final seat in seats) {
      final trimmed = seat.floor?.trim();
      final key = (trimmed != null && trimmed.isNotEmpty) ? trimmed : 'unassigned';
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
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          if (group.indoor.isNotEmpty)
            _SeatTiles(
              seats: group.indoor,
              onTap: onTap,
              myBookingsBySeatId: myBookingsBySeatId,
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(l10n.seatFilterAllOption),
                  selected: selectedTypes.isEmpty,
                  onSelected: (_) => onClear(),
                ),
                const SizedBox(width: 8),
                for (final type in availableTypes) ...[
                  FilterChip(
                    label: Text(_seatTypeLabel(l10n, type)),
                    selected: selectedTypes.contains(type),
                    onSelected: (_) => onToggle(type),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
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

  const _SeatTiles({
    required this.seats,
    required this.onTap,
    required this.myBookingsBySeatId,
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
        final color = isMine
            ? _myBookingColor(myBooking.status)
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
                        seat.name ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isMine ? l10n.reservedByYouLabel : _statusLabel(l10n, seat.status),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isMine ? 9 : 10,
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        l10n.seatCapacityRange(seat.capacityMin, seat.capacityMax),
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
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    child: const Icon(
                      Icons.bookmark,
                      size: 10,
                      color: Colors.white,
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
/// [_BookingStatusBanner] and [_YourBookingCard] below.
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

String _statusLabel(AppLocalizations l10n, String status) {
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

/// Localizes a seats.seat_type value (see public.seat_type enum) — used by
/// both the seating filter bar and the seat-detail sheet's type chips, so
/// switching languages stays consistent everywhere a seat type is shown.
/// Falls back to [formatEnumLabel] for any value not in the enum yet.
String _seatTypeLabel(AppLocalizations l10n, String type) {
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

/// Same confirm dialog My Bookings' swipe-to-cancel uses — kept consistent
/// so "cancel a pending request" reads the same everywhere it's offered.
Future<bool> _confirmCancelRequest(BuildContext context) async {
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

String _formatDateTime(AppLocalizations l10n, DateTime dt) {
  final now = DateTime.now();
  final isToday =
      dt.year == now.year && dt.month == now.month && dt.day == now.day;
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  final time = '$hour:$minute';
  return isToday ? l10n.todayAt(time) : '${dt.month}/${dt.day} $time';
}

class _SeatDetailSheet extends ConsumerStatefulWidget {
  final Seat seat;
  final BookingWithDetails? existingBooking;
  final void Function(Booking booking, String seatName) onBooked;

  const _SeatDetailSheet({
    required this.seat,
    this.existingBooking,
    required this.onBooked,
  });

  @override
  ConsumerState<_SeatDetailSheet> createState() => _SeatDetailSheetState();
}

class _SeatDetailSheetState extends ConsumerState<_SeatDetailSheet> {
  late int _partySize;
  DateTime? _pickedTime;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _partySize = widget.seat.capacityMin;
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
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.seatCapacityRange(seat.capacityMin, seat.capacityMax) +
                  (seat.floor != null ? ' · ${l10n.floorLabel(seat.floor!)}' : ''),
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
                        label: Text(_seatTypeLabel(l10n, t)),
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
                l10n.seatUnavailableMessage(_statusLabel(l10n, seat.status)),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              )
            else ...[
              Text(l10n.partySizeLabel, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: _partySize > 1
                        ? () => setState(() => _partySize--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$_partySize', style: Theme.of(context).textTheme.titleMedium),
                  IconButton(
                    onPressed: () => setState(() => _partySize++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(l10n.whenLabel, style: Theme.of(context).textTheme.titleSmall),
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
                          : _formatDateTime(l10n, _pickedTime!),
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

class _BookingStatusBanner extends ConsumerWidget {
  final String bookingId;
  final String? seatName;

  const _BookingStatusBanner({required this.bookingId, this.seatName});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirmCancelRequest(context);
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
        final (String label, Color color, IconData icon) = switch (booking.status) {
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
                      style: TextStyle(color: color, fontWeight: FontWeight.w600),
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

/// Shown inside the seat-detail sheet instead of the booking form when the
/// current user already has a pending/confirmed booking on this seat —
/// otherwise a seat they booked just looks permanently "unavailable" with
/// no indication it's their own request.
class _YourBookingCard extends ConsumerWidget {
  final BookingWithDetails booking;

  const _YourBookingCard({required this.booking});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final confirmed = await _confirmCancelRequest(context);
    if (!confirmed) return;
    HapticsService.tap();
    await ref
        .read(bookingRepositoryProvider)
        .deleteBooking(booking.booking.id);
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
                      style: TextStyle(color: color, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.yourBookingSubtitle(
                        booking.booking.partySize,
                        _formatDateTime(l10n, booking.booking.startTime),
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
