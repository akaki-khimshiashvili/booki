// test/randomizer_dialog_test.dart
//
// Smoke test for the Randomizer popup: it never picks anything itself
// any more — it composes a free-text request for BookiAI and resolves to
// that string. Covers Venue mode (default "something different", then multi
// cuisine + multi district) and Food mode (random suggestions, search, pick,
// compose).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/venues/data/venue_model.dart';
import 'package:booki/features/venues/presentation/providers/venue_provider.dart';
import 'package:booki/features/venues/presentation/providers/filter_options_provider.dart';
import 'package:booki/features/venues/presentation/widgets/randomizer_dialog.dart';
import 'package:booki/features/settings/presentation/providers/profile_provider.dart';

Venue _venue(
  String id,
  String title, {
  String? districtName,
  String? districtId,
}) {
  return Venue(
    id: id,
    title: title,
    primaryCategory: 'restaurant',
    districtId: districtId,
    districtName: districtName,
    ratingAvg: 4.5,
    ratingCount: 10,
    coverImagePath: null, // keeps Venue.coverImageUrl from touching Supabase
    cuisines: const ['georgian'],
    totalCount: 3,
    isOpen: true,
  );
}

final _mockVenues = [
  _venue('v1', 'Old Tbilisi Cellar', districtName: 'Vake', districtId: 'd1'),
  _venue('v2', 'Saburtalo Bistro', districtName: 'Saburtalo', districtId: 'd2'),
  _venue('v3', 'Fungo Pizzeria', districtName: 'Vake', districtId: 'd1'),
  _venue('v4', 'Mtatsminda Terrace'),
  _venue('v5', 'Sololaki Wine Bar'),
  _venue('v6', 'Vera Bakery'),
  _venue('v7', 'Rustaveli Grill'),
];

String? _lastResult;

Widget _harness() {
  _lastResult = null;
  return ProviderScope(
    overrides: [
      venuesProvider.overrideWith((ref) => Stream.value(_mockVenues)),
      allCuisinesProvider.overrideWith(
        (ref) => Stream.value(['georgian', 'italian']),
      ),
      districtsProvider.overrideWith(
        (ref) => Stream.value([
          (id: 'd1', name: 'Vake'),
          (id: 'd2', name: 'Saburtalo'),
        ]),
      ),
      userProfileProvider.overrideWith(
        (ref) => Stream.value(
          UserProfile(email: 'diner@example.com', cuisineInterests: const []),
        ),
      ),
    ],
    child: MaterialApp(
      supportedLocales: supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () async {
                _lastResult = await showRandomizer(context);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'venue mode defaults to "something different" and composes a prompt',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Randomizer'), findsOneWidget);
      expect(find.text('Something different'), findsOneWidget);
      expect(find.text('Vake'), findsOneWidget);

      await tester.ensureVisible(find.text('Randomize'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Randomize'));
      await tester.pumpAndSettle();

      expect(_lastResult, isNotNull);
      expect(_lastResult, contains('Surprise me with a great restaurant'));
      expect(_lastResult, contains('Also tell me what I should eat there'));
      expect(
        _lastResult,
        contains("totally different from what I'd usually pick"),
      );
      // Default district ("Anywhere") -> no district clause appended.
      expect(_lastResult, isNot(contains('serving')));
      expect(_lastResult, isNot(contains(' in ')));
    },
  );

  testWidgets(
    'venue mode: selecting multiple cuisines and districts composes both into the prompt',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Choose cuisines'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose cuisines'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Georgian'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Georgian'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Italian'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Italian'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Vake'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vake'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saburtalo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saburtalo'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Randomize'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Randomize'));
      await tester.pumpAndSettle();

      expect(_lastResult, isNotNull);
      expect(_lastResult, contains('serving Georgian or Italian'));
      expect(_lastResult, contains('in Vake or Saburtalo'));
    },
  );

  testWidgets('food mode: picking a venue composes a venue-specific prompt', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();

    // Randomize stays in place (so the popup never resizes) but is
    // disabled until a venue is picked — tapping it does nothing.
    await tester.tap(find.text('Randomize'));
    await tester.pumpAndSettle();
    expect(_lastResult, isNull);
    // Five random suggestions show straight away, before any search.
    final shown = _mockVenues.where(
      (v) => find.text(v.title).evaluate().isNotEmpty,
    );
    expect(shown.length, 5);

    await tester.enterText(find.byType(TextField), 'fungo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fungo Pizzeria'));
    await tester.pumpAndSettle();

    expect(find.text('Fungo Pizzeria'), findsOneWidget);
    await tester.ensureVisible(find.text('Randomize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Randomize'));
    await tester.pumpAndSettle();

    expect(_lastResult, isNotNull);
    expect(_lastResult, contains('Fungo Pizzeria'));
  });

  testWidgets('the ? button reveals how the randomizer works', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final help = find.textContaining('BookiAI picks a restaurant for you');
    expect(help.hitTestable(), findsNothing);

    await tester.tap(find.byIcon(Icons.question_mark_rounded));
    await tester.pumpAndSettle();
    expect(help.hitTestable(), findsOneWidget);

    await tester.tap(find.byIcon(Icons.question_mark_rounded));
    await tester.pumpAndSettle();
    expect(help.hitTestable(), findsNothing);
  });

  testWidgets(
    'switching Food -> Venue shows every chip on the first frame, and Food keeps its search',
    (tester) async {
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'fungo');
      await tester.pumpAndSettle();

      // Back to Venue: the district/cuisine data must still be loaded —
      // no re-fetch, so the chips are there on the very first frame.
      await tester.tap(find.text('Venue'));
      await tester.pump();
      expect(find.text('Vake'), findsOneWidget);
      expect(find.text('Saburtalo'), findsOneWidget);
      expect(find.text('Choose cuisines'), findsOneWidget);
      await tester.pumpAndSettle();

      // And Food still has the diner's query and its filtered result.
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect(find.text('fungo'), findsOneWidget);
      expect(find.text('Fungo Pizzeria'), findsOneWidget);
      expect(find.text('Old Tbilisi Cellar'), findsNothing);
    },
  );
}
