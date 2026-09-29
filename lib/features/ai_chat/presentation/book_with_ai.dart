// lib/features/ai_chat/presentation/book_with_ai.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/widgets/auth_prompt.dart';
import '../../booking/presentation/screens/booking_screen.dart';
import 'providers/chat_provider.dart';
import 'screens/ai_chat_screen.dart';
import 'widgets/chat_booking_form_sheet.dart';

/// "Book a table" everywhere outside the chat: the same form Booki AI's own
/// venue cards open (party size, time, seating, note), and once it's filled
/// in, a fresh Booki AI conversation that starts from exactly that request
/// and finds a matching free table. The form's "see live seats" link still
/// goes straight to the venue's seat map for diners who'd rather pick
/// themselves.
///
/// Booking needs an account: a guest is asked to sign in first, and goes
/// straight on to the form once they have.
Future<void> bookTableWithAi(
  BuildContext context, {
  required String venueId,
  required String venueTitle,
}) async {
  if (!await requireSignIn(context, reason: AuthPromptReason.book) ||
      !context.mounted) {
    return;
  }
  final repo = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(chatRepositoryProvider);
  final navigator = Navigator.of(context);

  final outcome = await showChatBookingForm(
    context,
    venueTitle: venueTitle,
    seats: repo.fetchVenueSeatShapes(venueId),
  );
  if (outcome == null || !navigator.mounted) return;

  switch (outcome) {
    case ChatBookingFormOpenLiveSeats():
      navigator.push(
        MaterialPageRoute(
          builder: (_) =>
              BookingScreen(venueId: venueId, venueTitle: venueTitle),
        ),
      );
    case ChatBookingFormSubmitted(:final form):
      navigator.push(
        MaterialPageRoute(
          builder: (_) => AiChatScreen(
            initialBooking: (venueTitle: venueTitle, form: form),
          ),
        ),
      );
  }
}
