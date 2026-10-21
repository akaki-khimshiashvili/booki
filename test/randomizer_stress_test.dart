// test/randomizer_stress_test.dart
//
// Exhaustive + repeated checks on the Randomizer popup: every prompt the
// Venue tab can compose (both languages), how random and well-formed the
// Food tab's suggestions are across many openings, rapid tab switching,
// the fixed card size, layout on small screens / big text / dark mode,
// search, closing, double taps and reduced motion.
// ignore_for_file: avoid_print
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

// Expected text comes from the translations themselves, so rewording a
// Georgian string doesn't break the test, only a missing translation does.
final _ka = lookupAppLocalizations(const Locale('ka'));

Venue _venue(String id, String title, {String category = 'restaurant'}) {
  return Venue(
    id: id,
    title: title,
    primaryCategory: category,
    districtId: 'd1',
    districtName: 'Vake',
    ratingAvg: 4.5,
    ratingCount: 10,
    coverImagePath: null,
    cuisines: const ['georgian'],
    totalCount: 3,
    isOpen: true,
  );
}

const _poolTitles = [
  'Old Tbilisi Cellar',
  'Saburtalo Bistro',
  'Fungo Pizzeria',
  'Mtatsminda Terrace',
  'Sololaki Wine Kitchen',
  'Vera Bakery Cafe',
  'Rustaveli Grill',
  'Khinkali House',
  'Marjanishvili Diner',
  'Fabrika Coffee',
  'Lisi Lake Kitchen',
  'Didube Dumplings',
];

final _venues = [
  for (var i = 0; i < _poolTitles.length; i++)
    _venue('v$i', _poolTitles[i], category: i.isEven ? 'restaurant' : 'cafe'),
  // Not randomizable categories — must never be suggested or searchable.
  _venue('b1', 'Night Owl Bar', category: 'bar'),
  _venue('g1', 'Pixel Gaming Hub', category: 'gaming_hub'),
];

String? _result;
bool _closedWithoutResult = false;

Widget _harness({
  List<String> interests = const [],
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool reduceMotion = false,
}) {
  _result = null;
  _closedWithoutResult = false;
  return ProviderScope(
    overrides: [
      venuesProvider.overrideWith((ref) => Stream.value(_venues)),
      allCuisinesProvider.overrideWith(
        (ref) => Stream.value(['georgian', 'italian', 'japanese', 'mexican']),
      ),
      districtsProvider.overrideWith(
        (ref) => Stream.value([
          (id: 'd1', name: 'Vake'),
          (id: 'd2', name: 'Saburtalo'),
          (id: 'd3', name: 'Old Town'),
        ]),
      ),
      userProfileProvider.overrideWith(
        (ref) => Stream.value(
          UserProfile(email: 'diner@example.com', cuisineInterests: interests),
        ),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: ThemeData(useMaterial3: true, brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: FilledButton(
              onPressed: () async {
                final r = await showRandomizer(context);
                _result = r;
                _closedWithoutResult = r == null;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

Future<void> _tapFinder(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Set<String> _shownVenues() => {
  for (final v in _venues)
    if (find.text(v.title).evaluate().isNotEmpty) v.title,
};

final _card = find.byWidgetPredicate(
  (w) =>
      w is Material &&
      w.shape is RoundedRectangleBorder &&
      (w.shape as RoundedRectangleBorder).side != BorderSide.none &&
      (w.shape as RoundedRectangleBorder).borderRadius ==
          BorderRadius.circular(28),
);

void _useScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // ---------------------------------------------------------------- prompts
  group('Venue prompt — every cuisine x district combination (EN)', () {
    const base = 'Surprise me with a great restaurant';
    const suffix = '. Also tell me what I should eat there!';
    final cuisineCases = <String, (List<String>, List<String>, String)>{
      // name: (interests, chips to tap, expected clause)
      'something different (default)': (
        const [],
        const [],
        " that's totally different from what I'd usually pick",
      ),
      'my interests, has interests': (
        const ['georgian'],
        const ['My interests'],
        ' that matches my usual taste',
      ),
      'my interests, none saved': (const [], const ['My interests'], ''),
      'choose cuisines: Georgian + Japanese': (
        const [],
        const ['Choose cuisines', 'Georgian', 'Japanese'],
        ' serving Georgian or Japanese',
      ),
      'choose cuisines: none ticked': (const [], const ['Choose cuisines'], ''),
    };
    final districtCases = <String, (List<String>, String)>{
      'anywhere': (const [], ''),
      'Vake': (const ['Vake'], ' in Vake'),
      'Vake + Old Town': (const ['Vake', 'Old Town'], ' in Vake or Old Town'),
    };

    for (final c in cuisineCases.entries) {
      for (final d in districtCases.entries) {
        testWidgets('${c.key} / ${d.key}', (tester) async {
          final (interests, chips, cuisineClause) = c.value;
          final (districtChips, districtClause) = d.value;
          await _open(tester, _harness(interests: interests));
          for (final chip in [...chips, ...districtChips]) {
            await _tapText(tester, chip);
          }
          await _tapText(tester, 'Randomize');

          final expected = '$base$cuisineClause$districtClause$suffix';
          print('  [${c.key} / ${d.key}] -> "$_result"');
          expect(_result, expected);
        });
      }
    }
  });

  group('Prompts in Georgian', () {
    testWidgets('venue: default + Vake', (tester) async {
      await _open(tester, _harness(locale: const Locale('ka')));
      expect(find.text(_ka.randomizerSheetTitle), findsOneWidget);
      await _tapText(tester, 'Vake');
      await _tapText(tester, _ka.randomizerRandomizeButton);
      print('  [ka venue] -> "$_result"');
      // Default scope is "something different", plus the picked district.
      expect(
        _result,
        '${_ka.randomizerPromptVenueBase} ${_ka.randomizerPromptCuisineOther} '
        '${_ka.randomizerPromptDistricts('Vake')}. '
        '${_ka.randomizerPromptVenueFoodSuffix}',
      );
    });

    testWidgets('food at a venue', (tester) async {
      await _open(tester, _harness(locale: const Locale('ka')));
      await _tapText(tester, _ka.randomizerModeFood);
      await tester.enterText(find.byType(TextField), 'fungo');
      await tester.pumpAndSettle();
      await _tapText(tester, 'Fungo Pizzeria');
      await _tapText(tester, _ka.randomizerRandomizeButton);
      print('  [ka food] -> "$_result"');
      expect(_result, _ka.randomizerPromptFoodAtVenue('Fungo Pizzeria'));
    });
  });

  // ------------------------------------------------------------ suggestions
  testWidgets(
    'Food suggestions over 30 openings: always 5, distinct, never a bar/hub, well spread',
    (tester) async {
      final timesShown = <String, int>{};
      final distinctSets = <String>{};
      for (var run = 0; run < 30; run++) {
        await _open(tester, _harness());
        await _tapText(tester, 'Food');
        final shown = _shownVenues();
        expect(shown.length, 5, reason: 'run $run showed $shown');
        expect(shown, isNot(contains('Night Owl Bar')));
        expect(shown, isNot(contains('Pixel Gaming Hub')));
        for (final t in shown) {
          timesShown[t] = (timesShown[t] ?? 0) + 1;
        }
        distinctSets.add((shown.toList()..sort()).join('|'));
        // Close so the next run starts from a fresh app.
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
      }
      final sorted = timesShown.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      print(
        '  distinct 5-venue sets across 30 openings: ${distinctSets.length}',
      );
      for (final e in sorted) {
        print('  ${e.key.padRight(24)} ${'#' * e.value} ${e.value}');
      }
      // Expected ~12.5 appearances each (30 * 5 / 12).
      expect(timesShown.length, _poolTitles.length);
      expect(distinctSets.length, greaterThanOrEqualTo(25));
    },
  );

  testWidgets('suggestions and search survive 12 tab switches', (tester) async {
    await _open(tester, _harness());
    await _tapText(tester, 'Food');
    final first = _shownVenues();
    for (var i = 0; i < 6; i++) {
      await _tapText(tester, 'Venue');
      // Every chip present on the first settled frame back on Venue.
      expect(find.text('Old Town'), findsOneWidget);
      expect(find.text('Choose cuisines'), findsOneWidget);
      await _tapText(tester, 'Food');
      expect(_shownVenues(), first, reason: 'switch $i reshuffled');
    }
    await tester.enterText(find.byType(TextField), 'kitchen');
    await tester.pumpAndSettle();
    await _tapText(tester, 'Venue');
    await _tapText(tester, 'Food');
    expect(_shownVenues(), {'Sololaki Wine Kitchen', 'Lisi Lake Kitchen'});
  });

  testWidgets('hammering the tabs mid-animation (40 taps) never throws', (
    tester,
  ) async {
    await _open(tester, _harness());
    for (var i = 0; i < 40; i++) {
      await tester.tap(find.text(i.isEven ? 'Food' : 'Venue'));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Ended on Venue (last tap index 39 is odd).
    expect(find.text('Old Town'), findsOneWidget);
  });

  // --------------------------------------------------------------- layout
  testWidgets('card keeps one fixed size in every state', (tester) async {
    _useScreen(tester, const Size(390, 844));
    await _open(tester, _harness());
    final sizes = <String, Size>{};
    sizes['venue'] = tester.getSize(_card);
    await _tapText(tester, 'Choose cuisines');
    sizes['venue + cuisine list'] = tester.getSize(_card);
    await tester.tap(find.byIcon(Icons.question_mark_rounded));
    await tester.pumpAndSettle();
    sizes['help'] = tester.getSize(_card);
    await tester.tap(find.text('Food').first);
    await tester.pumpAndSettle();
    sizes['food suggestions'] = tester.getSize(_card);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    sizes['food no results'] = tester.getSize(_card);
    await tester.enterText(find.byType(TextField), 'fungo');
    await tester.pumpAndSettle();
    await _tapText(tester, 'Fungo Pizzeria');
    sizes['food venue picked'] = tester.getSize(_card);
    sizes.forEach((k, v) => print('  ${k.padRight(22)} $v'));
    expect(sizes.values.toSet().length, 1);
  });

  const screens = {
    'small phone 320x568': Size(320, 568),
    'phone 390x844': Size(390, 844),
    'tablet 820x1180': Size(820, 1180),
  };
  for (final screen in screens.entries) {
    for (final scale in [1.0, 1.4, 2.0]) {
      for (final dark in [false, true]) {
        for (final ka in [false, true]) {
          final name =
              '${screen.key}, text x$scale, ${dark ? 'dark' : 'light'}, '
              '${ka ? 'ka' : 'en'}';
          testWidgets('no overflow: $name', (tester) async {
            _useScreen(tester, screen.value);
            await _open(
              tester,
              _harness(
                textScale: scale,
                brightness: dark ? Brightness.dark : Brightness.light,
                locale: Locale(ka ? 'ka' : 'en'),
              ),
            );
            await _tapText(
              tester,
              ka ? _ka.randomizerCuisineSelect : 'Choose cuisines',
            );
            // On short cards the header/tabs scroll with the content, so
            // bring each control into view before tapping it.
            await _tapFinder(tester, find.byIcon(Icons.question_mark_rounded));
            expect(
              find.text(ka ? _ka.randomizerCuisineSelect : 'Choose cuisines'),
              findsNothing,
            );
            await _tapFinder(
              tester,
              find.text(ka ? _ka.randomizerModeFood : 'Food').first,
            );
            await tester.enterText(find.byType(TextField), 'fungo');
            await tester.pumpAndSettle();
            await _tapText(tester, 'Fungo Pizzeria');
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }

  // ------------------------------------------------------- search / actions
  testWidgets('search: case-insensitive, empty state, clear, bars hidden', (
    tester,
  ) async {
    await _open(tester, _harness());
    await _tapText(tester, 'Food');
    final suggestions = _shownVenues();

    await tester.enterText(find.byType(TextField), 'FUNGO');
    await tester.pumpAndSettle();
    expect(_shownVenues(), {'Fungo Pizzeria'});

    await tester.enterText(find.byType(TextField), 'night owl');
    await tester.pumpAndSettle();
    expect(find.text('No venues found'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).last);
    await tester.pumpAndSettle();
    expect(_shownVenues(), suggestions);
  });

  testWidgets('Change venue returns to the same suggestions', (tester) async {
    await _open(tester, _harness());
    await _tapText(tester, 'Food');
    final suggestions = _shownVenues();
    await _tapText(tester, suggestions.first);
    expect(find.text('Change'), findsOneWidget);
    await _tapText(tester, 'Change');
    expect(_shownVenues(), suggestions);
  });

  testWidgets('Randomize is inert until a Food venue is picked', (
    tester,
  ) async {
    await _open(tester, _harness());
    await _tapText(tester, 'Food');
    await _tapText(tester, 'Randomize');
    expect(_result, isNull);
    expect(find.text('Randomizer'), findsOneWidget); // still open
  });

  testWidgets('double-tapping Randomize submits once and keeps the home page', (
    tester,
  ) async {
    await _open(tester, _harness());
    await tester.tap(find.text('Randomize'));
    await tester.tap(find.text('Randomize'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_result, isNotNull);
    expect(find.text('open'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing with ✕ or the backdrop returns nothing', (tester) async {
    await _open(tester, _harness());
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(_closedWithoutResult, isTrue);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_closedWithoutResult, isTrue);
    expect(find.text('Randomizer'), findsNothing);
  });

  testWidgets('choices are remembered between openings', (tester) async {
    await _open(tester, _harness());
    await _tapText(tester, 'Saburtalo');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _tapText(tester, 'Randomize');
    expect(_result, contains('in Saburtalo'));
  });

  testWidgets('help: ? shows both sections, a tab tap goes back', (
    tester,
  ) async {
    await _open(tester, _harness());
    await tester.tap(find.byIcon(Icons.question_mark_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('BookiAI picks a restaurant'), findsOneWidget);
    expect(find.textContaining('Already know where'), findsOneWidget);
    // .first = the tab (the help panel has its own "Food" heading).
    await tester.tap(find.text('Food').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Already know where'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('reduced motion: full flow works with zero-length animations', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(reduceMotion: true));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Food'));
    await tester.pump();
    final pick = _shownVenues().first;
    await tester.ensureVisible(find.text(pick));
    await tester.pump();
    await tester.tap(find.text(pick));
    await tester.pump();
    expect(find.text('Change'), findsOneWidget);
    await tester.tap(find.text('Randomize'));
    await tester.pumpAndSettle();
    expect(_result, startsWith("I'm heading to"));
  });
}
