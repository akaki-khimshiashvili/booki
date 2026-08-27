// lib/features/ai_chat/presentation/widgets/booking_request_placeholder_card.dart
import 'package:flutter/material.dart';
import '../../../booking/presentation/screens/bookings_overview_screen.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Stands in for [SuggestedSeatCard] when a past conversation is reopened.
/// The AI's seat suggestion is deliberately never persisted (a seat that
/// was free minutes ago may not be anymore — see [SuggestedSeatInfo]), so
/// there's nothing live left to show. Without this, the card a diner saw
/// while chatting would just silently be gone on revisit, reading as a
/// bug rather than an ephemeral-by-design choice — this makes that
/// disappearance legible and still gives them somewhere useful to go: the
/// real booking (or its absence) lives in the Bookings tab regardless of
/// what this chat message shows.
class BookingRequestPlaceholderCard extends StatelessWidget {
  const BookingRequestPlaceholderCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.8,
      ),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.event_seat_outlined,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.bookingRequestPlaceholderText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          PressFeedback(
            child: TextButton(
              onPressed: () {
                HapticsService.tap();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const BookingsOverviewScreen(),
                  ),
                );
              },
              child: Text(l10n.visitBookingsButton),
            ),
          ),
        ],
      ),
    );
  }
}
