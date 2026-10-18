import 'dart:async';

import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/presentation/widgets/chat_booking_form_sheet.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

BookableSeatShape seat(Set<String> types, int min, int max) =>
    BookableSeatShape(types: types, capacityMin: min, capacityMax: max);

final allSeats = [
  for (final t in [
    'standard',
    'outdoor',
    'window',
    'bar_counter',
    'private_room',
    'tv',
  ])
    seat({t}, 1, 10),
];

void main() {
  seatAvailabilityTests();

  Future<ChatBookingFormOutcome?> Function() openForm(WidgetTester tester) {
    ChatBookingFormOutcome? outcome;
    var done = false;
    return () async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  outcome = await showChatBookingForm(
                    context,
                    venueTitle: 'Piano',
                    seats: Future.value(allSeats),
                  );
                  done = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return done ? outcome : null;
    };
  }

  testWidgets('explains required vs optional and needs a time first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await openForm(tester)();

    expect(find.text('Piano'), findsOneWidget);
    expect(find.text('Required'), findsNWidgets(2));
    expect(find.text('Optional'), findsNWidgets(2));
    expect(find.text('Choose a time to continue'), findsOneWidget);

    // Submitting without a time does nothing — the sheet stays open.
    await tester.tap(find.text('Find my table'));
    await tester.pumpAndSettle();
    expect(find.text('Find my table'), findsOneWidget);
  });

  testWidgets('returns exactly what the diner filled in', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    ChatBookingFormOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => outcome = await showChatBookingForm(
                context,
                venueTitle: 'Piano',
                seats: Future.value(allSeats),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded)); // 2 -> 3
    await tester.tap(find.byIcon(Icons.add_rounded)); // 3 -> 4
    await tester.tap(find.text('Now'));
    await tester.tap(find.text('Outdoor'));
    await tester.enterText(find.byType(TextField), 'birthday');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find my table'));
    await tester.tap(find.text('Find my table'));
    await tester.pumpAndSettle();

    expect(outcome, isA<ChatBookingFormSubmitted>());
    final form = (outcome! as ChatBookingFormSubmitted).form;
    expect(form.partySize, 4);
    expect(form.time, 'now');
    expect(form.seatPreference, 'outdoor');
    expect(form.note, 'birthday');
  });

  testWidgets('pre-fills party, time, and seating extracted by Booki AI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    ChatBookingFormOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => outcome = await showChatBookingForm(
                context,
                venueTitle: 'Piano',
                seats: Future.value(allSeats),
                initialPartySize: 4,
                initialTime: 'now',
                initialSeatPreference: 'outdoor',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find my table'));
    await tester.tap(find.text('Find my table'));
    await tester.pumpAndSettle();

    final form = (outcome! as ChatBookingFormSubmitted).form;
    expect(form.partySize, 4);
    expect(form.time, 'now');
    expect(form.seatPreference, 'outdoor');
  });

  testWidgets('optional seating can be cleared again', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    ChatBookingFormOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => outcome = await showChatBookingForm(
                context,
                venueTitle: 'Piano',
                seats: Future.value(allSeats),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Now'));
    await tester.tap(find.text('Window'));
    await tester.tap(find.text('Window')); // tap again clears it
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find my table'));
    await tester.tap(find.text('Find my table'));
    await tester.pumpAndSettle();

    final form = (outcome! as ChatBookingFormSubmitted).form;
    expect(form.partySize, 2);
    expect(form.seatPreference, isNull);
    expect(form.note, isNull);
  });

  testWidgets('View live seats hands back the seat-map choice', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    ChatBookingFormOutcome? outcome;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => outcome = await showChatBookingForm(
                context,
                venueTitle: 'Piano',
                seats: Future.value(allSeats),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('View live seats'));
    await tester.tap(find.text('View live seats'));
    await tester.pumpAndSettle();

    expect(outcome, isA<ChatBookingFormOpenLiveSeats>());
  });
}

Future<void> _openWith(
  WidgetTester tester,
  Future<List<BookableSeatShape>> seats,
) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showChatBookingForm(context, venueTitle: 'Piano', seats: seats),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void seatAvailabilityTests() {
  testWidgets('only offers seating the venue really has', (tester) async {
    await _openWith(
      tester,
      Future.value([
        seat({'outdoor'}, 1, 4),
        seat({'bar_counter'}, 1, 2),
      ]),
    );
    expect(find.text('Outdoor'), findsOneWidget);
    expect(find.text('Bar Counter'), findsOneWidget);
    expect(find.text('Window'), findsNothing);
    expect(find.text('Private Room'), findsNothing);
    expect(find.text('TV'), findsNothing);
    expect(find.text('Indoor'), findsNothing);
  });

  testWidgets('a single kind of table is stated, not offered as a choice', (
    tester,
  ) async {
    await _openWith(
      tester,
      Future.value([
        seat({'window'}, 1, 4),
      ]),
    );
    expect(find.text('All tables here are window.'), findsOneWidget);
    expect(find.text('Window'), findsNothing);
  });

  testWidgets('no typed seats (or a failed lookup) lets Booki AI pick', (
    tester,
  ) async {
    await _openWith(tester, Future.value(<BookableSeatShape>[]));
    expect(
      find.text('Booki AI will pick the best free table here.'),
      findsOneWidget,
    );
    expect(find.text('Outdoor'), findsNothing);
  });

  testWidgets('shows that it is checking while seats load', (tester) async {
    final pending = Completer<List<BookableSeatShape>>();
    await _openWith(tester, pending.future);
    expect(find.text('Checking which seating this venue has…'), findsOneWidget);
    pending.complete([
      seat({'outdoor'}, 1, 6),
      seat({'tv'}, 1, 6),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Outdoor'), findsOneWidget);
    expect(find.text('TV'), findsOneWidget);
  });

  testWidgets('offers only seating whose tables fit the party (Honoré)', (
    tester,
  ) async {
    // Honoré's real tables: outdoor 2-4, private room 6-12, bar 1-2,
    // standard/window 2-4.
    await _openWith(
      tester,
      Future.value([
        seat({'outdoor'}, 2, 4),
        seat({'private_room'}, 6, 12),
        seat({'bar_counter'}, 1, 2),
        seat({'standard', 'window'}, 2, 4),
      ]),
    );
    // Party of 2: outdoor, bar, indoor, window — no private room (6+).
    expect(find.text('Outdoor'), findsOneWidget);
    expect(find.text('Bar Counter'), findsOneWidget);
    expect(find.text('Private Room'), findsNothing);

    await tester.tap(find.text('Outdoor'));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    // Party of 6: only the private room seats them.
    expect(find.text('Outdoor'), findsNothing);
    expect(find.text('All tables here are private room.'), findsOneWidget);
  });

  testWidgets('a chosen seating that stops fitting is dropped', (tester) async {
    ChatBookingFormOutcome? outcome;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => outcome = await showChatBookingForm(
                context,
                venueTitle: 'Honoré',
                seats: Future.value([
                  seat({'outdoor'}, 2, 4),
                  seat({'standard'}, 2, 8),
                ]),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outdoor'));
    await tester.tap(find.text('Now'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add_rounded)); // -> 5
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Find my table'));
    await tester.tap(find.text('Find my table'));
    await tester.pumpAndSettle();
    final form = (outcome! as ChatBookingFormSubmitted).form;
    expect(form.partySize, 5);
    expect(form.seatPreference, isNull);
  });

  testWidgets('says so when no single table fits the party', (tester) async {
    await _openWith(
      tester,
      Future.value([
        seat({'outdoor'}, 1, 2),
      ]),
    );
    await tester.tap(find.byIcon(Icons.add_rounded)); // 2 -> 3
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No single table here seats 3 — Booki AI will find the closest fit.',
      ),
      findsOneWidget,
    );
  });
}
