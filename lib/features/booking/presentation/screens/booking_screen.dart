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

class _BookingScreenState extends ConsumerState<BookingScreen> {
  String? _activeBookingId;
  String? _activeBookingSeatName;
  String? _lastKnownStatus;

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
    // Keep this alive/current for the lifetime of this screen so
    // _openSeatDetail's lookup is never stale.
    ref.watch(myBookingsProvider);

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
                return _SeatGrid(seats: seats, onTap: _openSeatDetail);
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

  const _SeatGrid({required this.seats, required this.onTap});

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
          if (group.indoor.isNotEmpty) _SeatTiles(seats: group.indoor, onTap: onTap),
          if (group.outdoor.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              l10n.outdoorLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            _SeatTiles(seats: group.outdoor, onTap: onTap),
          ],
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _SeatTiles extends StatelessWidget {
  final List<Seat> seats;
  final ValueChanged<Seat> onTap;

  const _SeatTiles({required this.seats, required this.onTap});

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
        final color = _statusColor(seat.status);
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onTap(seat),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: color.withValues(alpha: 0.5)),
              color: color.withValues(alpha: 0.1),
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
                  _statusLabel(l10n, seat.status),
                  style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600),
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
        );
      },
    );
  }
}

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
                        label: Text(formatEnumLabel(t)),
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
          child: Row(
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
      child: Row(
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
    );
  }
}
