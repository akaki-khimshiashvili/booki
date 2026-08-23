// test/randomizer_sheet_test.dart
//
// Smoke test for the Randomizer popup: it never picks anything itself
// any more — it composes a free-text request for BookiAI and resolves to
// that string. Covers Venue mode (default "my interests", then multi
// cuisine + multi district) and Food mode (search, pick, compose).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/venues/data/venue_model.dart';
import 'package:booki/features/venues/presentation/providers/venue_provider.dart';
import 'package:booki/features/venues/presentation/providers/filter_options_provider.dart';
import 'package:booki/features/venues/presentation/widgets/randomizer_sheet.dart';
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
];

String? _lastResult;

Widget _harness() {
  _lastResult = null;
  return ProviderScope(
    overrides: [
      venuesProvider.overrideWith((ref) async => _mockVenues),
      allCuisinesProvider.overrideWith((ref) async => ['georgian', 'italian']),
      districtsProvider.overrideWith(
        (ref) async => [
          (id: 'd1', name: 'Vake'),
          (id: 'd2', name: 'Saburtalo'),
        ],
      ),
      userProfileProvider.overrideWith(
        (ref) async =>
            UserProfile(email: 'diner@example.com', cuisineInterests: const []),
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
                _lastResult = await showRandomizerSheet(context);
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
  testWidgets('venue mode defaults to "my interests" and composes a prompt', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Randomizer'), findsOneWidget);
    expect(find.text('My interests'), findsOneWidget);
    expect(find.text('Vake'), findsOneWidget);

    await tester.ensureVisible(find.text('Randomize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Randomize'));
    await tester.pumpAndSettle();

    expect(_lastResult, isNotNull);
    expect(_lastResult, contains('Surprise me with a great restaurant'));
    expect(_lastResult, contains('Also tell me what I should eat there'));
    // No cuisine interests set + default district ("Anywhere") -> no
    // cuisine/district clause should have been appended.
    expect(_lastResult, isNot(contains('serving')));
    expect(_lastResult, isNot(contains(' in ')));
  });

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
      expect(_lastResult, contains('serving Georgian, Italian'));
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

    expect(find.text('Randomize'), findsNothing);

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
}
