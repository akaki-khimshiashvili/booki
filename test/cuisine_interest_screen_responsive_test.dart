// test/cuisine_interest_screen_responsive_test.dart
//
// Regression test for "widgets are different sizes" / "3 per row minimum
// on small phones": pumps the cuisine-interest picker at real device
// widths (a small phone, a typical phone, a large phone, and a tablet)
// and asserts there's no layout overflow, and that on the narrowest
// width the grid actually lays out (at least) 3 tiles per row.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/onboarding/presentation/screens/cuisine_interest_screen.dart';
import 'package:booki/features/venues/presentation/providers/filter_options_provider.dart';

const _cuisines = <String>[
  'asian',
  'bakery_desserts',
  'bbq',
  'burgers',
  'fast_food',
  'fusion',
  'georgian',
  'georgian_khachapuri',
  'italian',
  'mediterranean',
  'pizza',
  'seafood',
  'sushi',
  'vegan',
];

Widget _harness() {
  return ProviderScope(
    overrides: [
      // Avoids touching Supabase entirely — this test is purely about
      // layout, not data fetching.
      allCuisinesProvider.overrideWith((ref) async => _cuisines),
    ],
    child: MaterialApp(
      supportedLocales: supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const CuisineInterestScreen(isOnboarding: true),
    ),
  );
}

void main() {
  final sizes = <String, Size>{
    'small phone (iPhone SE / 320dp-class Android)': const Size(320, 568),
    'medium phone (iPhone 12/13/14)': const Size(390, 844),
    'large phone (Pro Max / large Android)': const Size(430, 932),
    'tablet / unfolded': const Size(768, 1024),
    // Short viewport (e.g. landscape, or a phone with a big keyboard/nav
    // bar eating vertical space) — the header used to be a fixed block
    // above the grid, which is exactly the shape of layout that breaks
    // first when height gets tight.
    'short viewport (landscape-ish)': const Size(640, 320),
  };

  for (final entry in sizes.entries) {
    testWidgets('no overflow on ${entry.key} (${entry.value})', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_harness());
      // Let the entrance stagger animation run to completion.
      await tester.pumpAndSettle(const Duration(milliseconds: 800));

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('at least 3 cuisine tiles fit per row on the narrowest phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle(const Duration(milliseconds: 800));

    // Every tile in the grid should report the same size (the original
    // bug: differently-sized tiles depending on label length) — and the
    // first three should share the same top offset, proving they're on
    // one row rather than having wrapped to fewer than 3 per row.
    final tileFinder = find.byType(AnimatedContainer);
    final sizesFound = tileFinder
        .evaluate()
        .map((e) => (e.renderObject as RenderBox).size)
        .toSet();
    expect(
      sizesFound.length,
      1,
      reason: 'All cuisine tiles should be exactly the same size',
    );

    final topOffsets = tileFinder
        .evaluate()
        .take(3)
        .map((e) => (e.renderObject as RenderBox).localToGlobal(Offset.zero).dy)
        .toSet();
    expect(
      topOffsets.length,
      1,
      reason: 'First 3 tiles should sit on the same row at this width',
    );
  });

  testWidgets('title and grid scroll together, not a fixed header', (
    tester,
  ) async {
    // Short enough that the header + grid definitely can't all fit
    // without scrolling — proves the title is inside the same
    // Scrollable as the grid rather than pinned in a fixed block above
    // it (which would just clip/overflow here instead).
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle(const Duration(milliseconds: 800));

    expect(tester.takeException(), isNull);

    final titleFinder = find.text('What do you love to eat?');
    expect(titleFinder, findsOneWidget);
    expect(
      find.ancestor(of: titleFinder, matching: find.byType(Scrollable)),
      findsOneWidget,
      reason: 'The title should live inside the same scrollable as the grid',
    );

    // The grid's own Scrollable exists too (GridView always builds one,
    // even with NeverScrollableScrollPhysics), but its physics must
    // actually be non-scrollable — otherwise it'd fight the outer
    // SingleChildScrollView for drag gestures instead of just riding
    // along with it.
    final gridScrollable = tester.widget<Scrollable>(
      find.descendant(
        of: find.byType(GridView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(gridScrollable.physics, isA<NeverScrollableScrollPhysics>());
  });
}
