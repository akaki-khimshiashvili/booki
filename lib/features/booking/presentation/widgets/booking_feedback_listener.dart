// lib/features/booking/presentation/widgets/booking_feedback_listener.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import 'booking_feedback_sheet.dart';

/// Invisible widget, mounted once on the permanent post-login root (see
/// CategoryHomeScreen), that watches the user's bookings live (the same
/// realtime stream `MyBookingsSection` already uses) and automatically
/// pops up [BookingFeedbackSheet] the moment a booking's seat gets
/// released — i.e. `Booking.needsFeedback` flips true. In-app only: if the
/// app was closed when the venue completed the booking, the prompt
/// appears next time this screen is built instead.
class BookingFeedbackListener extends ConsumerStatefulWidget {
  const BookingFeedbackListener({super.key});

  @override
  ConsumerState<BookingFeedbackListener> createState() =>
      _BookingFeedbackListenerState();
}

class _BookingFeedbackListenerState
    extends ConsumerState<BookingFeedbackListener> {
  // Bookings we've already opened the sheet for this session — guards
  // against re-showing it while waiting for the skip/submit write to echo
  // back through the realtime stream as feedback_prompted_at.
  final Set<String> _handledBookingIds = {};
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    // ref.listen only fires on *changes*, so explicitly check whatever the
    // provider already has cached (likely, since MyBookingsSection on the
    // same screen watches it too) once this widget is actually mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(myBookingsProvider).whenData(_maybeShow);
    });
  }

  void _maybeShow(List<BookingWithDetails> bookings) {
    if (_sheetOpen || !mounted) return;
    for (final b in bookings) {
      if (b.booking.needsFeedback && !_handledBookingIds.contains(b.booking.id)) {
        _handledBookingIds.add(b.booking.id);
        _sheetOpen = true;
        showBookingFeedbackSheet(
          context,
          bookingId: b.booking.id,
          venueTitle: b.venueTitle,
        ).then((_) => _sheetOpen = false);
        break; // one at a time
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<BookingWithDetails>>>(myBookingsProvider, (
      previous,
      next,
    ) {
      next.whenData(_maybeShow);
    });
    return const SizedBox.shrink();
  }
}
