// lib/features/booking/presentation/widgets/booking_reminder_scheduler.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/utils/tbilisi_time.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Invisible widget, mounted next to BookingOutcomeListener, that keeps
/// the OS-scheduled "Still coming?" reminders in step with the user's
/// bookings: one reminder an hour before every confirmed booking the diner
/// hasn't already answered, and none for anything else (declined,
/// cancelled, answered, or past its reminder time).
///
/// Reconciles against what the OS actually has pending on every update,
/// rather than tracking its own list, so it also self-heals across app
/// restarts -- a booking cancelled while the app was closed loses its
/// reminder the next time the bookings load.
class BookingReminderScheduler extends ConsumerStatefulWidget {
  const BookingReminderScheduler({super.key});

  @override
  ConsumerState<BookingReminderScheduler> createState() =>
      _BookingReminderSchedulerState();
}

class _BookingReminderSchedulerState
    extends ConsumerState<BookingReminderScheduler> {
  // Serializes syncs, so two quick booking updates can't interleave their
  // cancel/schedule calls; only the newest pending list is ever applied.
  bool _syncing = false;
  List<BookingWithDetails>? _queued;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(myBookingsProvider).whenData(_sync);
    });
  }

  Future<void> _sync(List<BookingWithDetails> bookings) async {
    if (_syncing) {
      _queued = bookings;
      return;
    }
    _syncing = true;
    try {
      await _apply(bookings);
      while (_queued != null && mounted) {
        final next = _queued!;
        _queued = null;
        await _apply(next);
      }
    } finally {
      _syncing = false;
    }
  }

  Future<void> _apply(List<BookingWithDetails> bookings) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    await NotificationService.localizeChannels(l10n);

    final wanted = {
      for (final b in bookings)
        if (b.booking.isConfirmed &&
            b.booking.guestConfirmedAt == null &&
            b.booking.reminderAt.isAfter(now))
          b.booking.id: b,
    };

    final scheduled = await NotificationService.scheduledReminderBookingIds();
    for (final id in scheduled.difference(wanted.keys.toSet())) {
      await NotificationService.cancelBookingReminder(id);
    }
    // Re-scheduled every time (same id, so it replaces): picks up a moved
    // start time or a language switch without any extra bookkeeping.
    for (final b in wanted.values) {
      await NotificationService.scheduleBookingReminder(
        bookingId: b.booking.id,
        at: b.booking.reminderAt,
        title: l10n.reminderNotificationTitle(b.venueTitle),
        body: l10n.reminderNotificationBody(
          b.seatName,
          formatTbilisiClock(b.booking.startTime),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<BookingWithDetails>>>(
      myBookingsProvider,
      (_, next) => next.whenData(_sync),
    );
    return const SizedBox.shrink();
  }
}
