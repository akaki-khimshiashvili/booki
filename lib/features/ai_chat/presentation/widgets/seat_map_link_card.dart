// lib/features/ai_chat/presentation/widgets/seat_map_link_card.dart
import 'package:flutter/material.dart';
import '../../data/chat_models.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Shown under an AI reply when a booking check found the venue but
/// couldn't put a table on a [SuggestedSeatCard] — the diner still has to
/// say when/for how many, nothing of the wanted kind is free at that time,
/// or it's fully booked. Opens the venue's live seat map (the same
/// [BookingScreen] "Find seat myself" leads to), so there's always a
/// one-tap way to pick a table and time themselves instead of a dead end.
class SeatMapLinkCard extends StatelessWidget {
  final SeatMapLink link;

  const SeatMapLinkCard({super.key, required this.link});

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
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.grid_view_outlined,
            size: 20,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.seatMapLinkText(link.venueTitle),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          PressFeedback(
            child: FilledButton.tonal(
              onPressed: () {
                HapticsService.tap();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BookingScreen(
                      venueId: link.venueId,
                      venueTitle: link.venueTitle,
                    ),
                  ),
                );
              },
              child: Text(l10n.openSeatMapButton),
            ),
          ),
        ],
      ),
    );
  }
}
