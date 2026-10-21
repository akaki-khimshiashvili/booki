import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/presentation/widgets/chat_venue_card.dart';
import 'package:booki/features/ai_chat/presentation/widgets/seat_map_link_card.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected text comes from the translations themselves, so rewording a
// Georgian string doesn't break the test, only a missing translation does.
final _ka = lookupAppLocalizations(const Locale('ka'));

Future<void> _pump(
  WidgetTester tester,
  SeatMapLink link, {
  void Function(String, String)? onBook,
  Locale locale = const Locale('en'),
}) async {
  final card = SeatMapLinkCard(link: link);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: onBook == null
            ? card
            : ChatBookingScope(onBook: onBook, child: card),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SeatMapLink _link(String? reason) =>
    SeatMapLink(venueId: 'v1', venueTitle: 'Paul Saburtalo', reason: reason);

void main() {
  testWidgets('missing details in chat: offers the booking form', (
    tester,
  ) async {
    String? bookedId;
    String? bookedTitle;
    await _pump(
      tester,
      _link('missing_details'),
      onBook: (id, title) {
        bookedId = id;
        bookedTitle = title;
      },
    );
    expect(find.text('Book a table'), findsOneWidget);
    expect(find.text('Open seat map'), findsNothing);

    await tester.tap(find.text('Book a table'));
    expect(bookedId, 'v1');
    expect(bookedTitle, 'Paul Saburtalo');
  });

  testWidgets('fully booked or closed today: seat map only', (tester) async {
    for (final reason in ['fully_booked_today', 'booking_closed_today']) {
      await _pump(tester, _link(reason), onBook: (_, _) {});
      expect(find.text('Open seat map'), findsOneWidget, reason: reason);
      expect(find.text('Book a table'), findsNothing, reason: reason);
    }
  });

  testWidgets('outside the chat: seat map only', (tester) async {
    await _pump(tester, _link('missing_details'));
    expect(find.text('Open seat map'), findsOneWidget);
  });

  testWidgets('Georgian', (tester) async {
    await _pump(
      tester,
      _link('missing_details'),
      onBook: (_, _) {},
      locale: const Locale('ka'),
    );
    expect(find.text(_ka.bookFormTitle), findsOneWidget);
    expect(find.text(_ka.seatMapFormText), findsOneWidget);
  });
}
