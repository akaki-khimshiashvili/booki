// lib/features/ai_chat/presentation/widgets/seat_map_link_card.dart
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import '../../data/chat_models.dart';
import 'chat_venue_card.dart' show ChatBookingScope;
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../../core/services/haptics_service.dart';
import '../../../../core/utils/apple_spring.dart';
import '../../../../core/widgets/press_feedback.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Shown under an AI reply when a booking check found the venue but
/// couldn't put a table on a [SuggestedSeatCard] — the diner still has to
/// say when/for how many, nothing of the wanted kind is free at that time,
/// or it's fully booked.
///
/// Inside Booki AI (a [ChatBookingScope] above) and when the venue can still
/// take a booking today, its action opens the booking form — the diner
/// answers who/when there instead of typing it out, and the form itself
/// links to the live seat map. When the venue is closed or full today, or
/// outside the chat, it opens the live seat map directly (the same
/// [BookingScreen] "Find seat myself" leads to), so there's never a dead end.
///
/// Stacked rather than one row: header (icon + venue), then the
/// explanation at full card width, then a full-width action — so the copy
/// never gets squeezed into a narrow column beside the button.
class SeatMapLinkCard extends StatefulWidget {
  final SeatMapLink link;

  const SeatMapLinkCard({super.key, required this.link});

  @override
  State<SeatMapLinkCard> createState() => _SeatMapLinkCardState();
}

class _SeatMapLinkCardState extends State<SeatMapLinkCard>
    with SingleTickerProviderStateMixin {
  // Same critically damped "materialize" entrance as [SuggestedSeatCard],
  // so both chat cards arrive with one consistent motion.
  late final AnimationController _enterController =
      AnimationController.unbounded(vsync: this, value: 0);
  bool _materializeStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_materializeStarted) return;
    _materializeStarted = true;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _enterController.value = 1;
    } else {
      _enterController.animateWith(
        SpringSimulation(appleSpring(response: 0.45), 0, 1, 0),
      );
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    super.dispose();
  }

  void _openSeatMap() {
    HapticsService.tap();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingScreen(
          venueId: widget.link.venueId,
          venueTitle: widget.link.venueTitle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final link = widget.link;
    final bookingScope = ChatBookingScope.maybeOf(context);
    final useForm = bookingScope != null && !link.isUnbookableToday;

    return AnimatedBuilder(
      animation: _enterController,
      builder: (context, child) {
        final t = _enterController.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: 0.94 + 0.06 * t,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.22),
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    useForm
                        ? Icons.event_seat_rounded
                        : Icons.grid_view_rounded,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    link.venueTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              useForm
                  ? l10n.seatMapFormText
                  : l10n.seatMapLinkText(link.venueTitle),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            PressFeedback(
              scale: 0.97,
              child: useForm
                  // The form is the primary path here, so a filled button.
                  ? FilledButton.icon(
                      onPressed: () {
                        HapticsService.tap();
                        bookingScope.onBook(link.venueId, link.venueTitle);
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.event_seat_rounded, size: 18),
                      label: Text(l10n.bookFormTitle),
                    )
                  : FilledButton.tonalIcon(
                      onPressed: _openSeatMap,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(l10n.openSeatMapButton),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
