// lib/features/booking/presentation/screens/bookings_overview_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/booking_model.dart';
import '../providers/booking_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/widgets/auth_prompt.dart';
import '../widgets/booking_card.dart';

/// The dedicated Bookings tab: whatever reservation is active right now
/// leads (seat + venue — "where it's booked"), with everything resolved
/// (declined/completed/expired) below as a plain history list. Anything
/// still pending (not yet confirmed, not yet resolved) counts as
/// "currently booked" too, so a booking is never just missing from both
/// sections while it's in that in-between state.
class BookingsOverviewScreen extends ConsumerStatefulWidget {
  const BookingsOverviewScreen({super.key});

  @override
  ConsumerState<BookingsOverviewScreen> createState() =>
      _BookingsOverviewScreenState();
}

class _BookingsOverviewScreenState
    extends ConsumerState<BookingsOverviewScreen> {
  bool _clearing = false;

  // Arriving from a "Still coming?" reminder tap (see AppShell): that
  // booking is scrolled into view and outlined for a moment, so the diner
  // lands right on the card that's asking for their answer.
  String? _highlightedId;
  Timer? _highlightTimer;
  final _cardKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    NotificationService.bookingToOpen.addListener(_onBookingToOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onBookingToOpen());
  }

  @override
  void dispose() {
    NotificationService.bookingToOpen.removeListener(_onBookingToOpen);
    _highlightTimer?.cancel();
    super.dispose();
  }

  void _onBookingToOpen() {
    final id = NotificationService.bookingToOpen.value;
    if (id == null || !mounted) return;
    setState(() => _highlightedId = id);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _highlightedId = null);
    });
    // Cleared after this frame, not synchronously, so AppShell's own
    // listener on the same notifier still sees the id.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.bookingToOpen.value = null;
      // Give the tab switch a moment to land before scrolling.
      Future.delayed(const Duration(milliseconds: 350), () {
        final ctx = _cardKeys[id]?.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.1,
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
          );
        }
      });
    });
  }

  GlobalKey _keyFor(String bookingId) =>
      _cardKeys.putIfAbsent(bookingId, GlobalKey.new);

  Future<void> _clearAll(List<BookingWithDetails> past) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.clearAllBookingsTitle),
        content: Text(l10n.clearAllBookingsMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.keepItButton),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.clearAllButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _clearing = true);
    try {
      await ref
          .read(bookingRepositoryProvider)
          .deleteBookings(past.map((b) => b.booking.id).toList());
    } finally {
      if (mounted) setState(() => _clearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (!ref.watch(isSignedInProvider)) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.bookingsPageTitle)),
        body: Padding(
          padding: EdgeInsets.only(
            bottom: AppBottomNav.reservedHeight(context),
          ),
          child: const GuestAuthPrompt(reason: AuthPromptReason.bookingsTab),
        ),
      );
    }

    final bookingsAsync = ref.watch(myBookingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bookingsPageTitle)),
      body: bookingsAsync.when(
        data: (bookings) {
          final current = bookings.where((b) => !b.booking.isResolved).toList();
          // Most recent first for history — the live query orders
          // ascending by start_time, which is the right order for
          // "what's coming up" but backwards for "what did I do last".
          final past = bookings
              .where((b) => b.booking.isResolved)
              .toList()
              .reversed
              .toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(myBookingsProvider),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + AppBottomNav.reservedHeight(context),
              ),
              children: [
                Text(
                  l10n.currentBookingsSectionTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (current.isEmpty)
                  _EmptySection(message: l10n.noCurrentBookingMessage)
                else
                  for (final booking in current) ...[
                    BookingCard(
                      key: _keyFor(booking.booking.id),
                      booking: booking,
                      highlighted: booking.booking.id == _highlightedId,
                    ),
                    const SizedBox(height: 14),
                  ],
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.pastBookingsSectionTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (past.isNotEmpty)
                      TextButton(
                        onPressed: _clearing ? null : () => _clearAll(past),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(l10n.clearAllButton),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (past.isEmpty)
                  _EmptySection(message: l10n.noPastBookingsMessage)
                else
                  for (final booking in past) ...[
                    BookingCard(booking: booking),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.bookingsLoadFailed)),
      ),
    );
  }
}

class _EmptySection extends StatelessWidget {
  final String message;

  const _EmptySection({required this.message});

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
            message,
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
