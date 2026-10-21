// lib/features/booking/presentation/widgets/booking_outcome_listener.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import '../screens/booking_screen.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Invisible widget, mounted once on the permanent post-login root
/// alongside BookingFeedbackListener (see CategoryHomeScreen), that
/// watches the user's bookings live (same stream the Bookings tab uses)
/// and reacts the moment one resolves out of pending:
///  - a real OS notification either way (system tray/lock screen, via
///    NotificationService -- not just something shown inside the app),
///  - plus, for a decline specifically, a small in-app dialog explaining
///    why and offering to look elsewhere. A confirmation doesn't get that
///    same in-app dialog -- it already has its own in-app celebration
///    wherever the booking/AI-suggestion sheet happens to be open (see
///    BookingStatusBanner), which a decline has nothing equivalent to
///    once that sheet's long since closed.
class BookingOutcomeListener extends ConsumerStatefulWidget {
  const BookingOutcomeListener({super.key});

  @override
  ConsumerState<BookingOutcomeListener> createState() =>
      _BookingOutcomeListenerState();
}

class _BookingOutcomeListenerState
    extends ConsumerState<BookingOutcomeListener> {
  final Map<String, String> _lastKnownStatus = {};
  bool _seeded = false;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    // Same reasoning as BookingFeedbackListener's initState: ref.listen
    // below only fires on *changes*, so this establishes the starting
    // baseline from whatever's already cached once this widget is
    // actually mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(myBookingsProvider).whenData(_processUpdate);
    });
  }

  void _processUpdate(List<BookingWithDetails> bookings) {
    if (!mounted) return;
    if (!_seeded) {
      // First sighting only establishes the baseline -- otherwise every
      // booking that was already resolved before this widget existed
      // (e.g. a cold app start) would read as a transition that "just
      // happened" and trigger a notification for something old.
      _seeded = true;
      for (final b in bookings) {
        _lastKnownStatus[b.booking.id] = b.booking.status;
      }
      return;
    }

    for (final b in bookings) {
      final previous = _lastKnownStatus[b.booking.id];
      final current = b.booking.status;
      _lastKnownStatus[b.booking.id] = current;
      if (previous == 'pending' && current != previous) {
        _handleResolved(b, current);
      }
    }
  }

  void _handleResolved(BookingWithDetails b, String status) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    NotificationService.localizeChannels(l10n);

    if (status == 'confirmed') {
      NotificationService.show(
        title: l10n.yourBookingTitle,
        body: l10n.bookingConfirmedMessage(b.seatName),
      );
      return;
    }
    if (status != 'cancelled') return;

    final message = _declineMessage(l10n, b.booking);
    NotificationService.show(
      title: l10n.bookingDeniedDialogTitle,
      body: message,
    );
    _showDeniedDialog(b, message);
  }

  /// Structured decline_reason -> the actual localized sentence -- see
  /// Booking.declineReason's doc comment for what each value means and
  /// where it's set (booki-partner's respond()).
  String _declineMessage(AppLocalizations l10n, Booking booking) {
    switch (booking.declineReason) {
      case 'food_unavailable':
        return l10n.bookingDeniedFoodUnavailableMessage(
          booking.declineNote ?? '',
        );
      case 'seat_conflict':
        return l10n.bookingDeniedSeatConflictMessage;
      default:
        return l10n.bookingDeniedGenericMessage;
    }
  }

  Future<void> _showDeniedDialog(BookingWithDetails b, String message) async {
    // At most one at a time -- if several requests resolve in a burst,
    // later ones still got their OS notification above; only the first
    // interrupts the diner in-app right away.
    if (_dialogOpen || !mounted) return;
    _dialogOpen = true;
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.bookingDeniedDialogTitle),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.okButton),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BookingScreen(
                    venueId: b.booking.venueId,
                    venueTitle: b.venueTitle,
                  ),
                ),
              );
            },
            child: Text(l10n.tryAnotherOptionButton),
          ),
        ],
      ),
    );
    _dialogOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<BookingWithDetails>>>(myBookingsProvider, (
      previous,
      next,
    ) {
      next.whenData(_processUpdate);
    });
    return const SizedBox.shrink();
  }
}
