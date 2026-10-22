// test/cuisine_interest_screen_responsive_test.dart
//
// Regression test for cuisine names wrapping onto a second line: pumps the
// cuisine-interest picker at real device widths (a small phone, a typical
// phone, a large phone, a tablet and a short viewport), in English and in
// Georgian (whose names run much wider), and asserts there's no layout
// overflow and that every cuisine name sits on a single line.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/core/utils/cuisine_labels.dart';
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
  'italian',
  'mediterranean',
  'pizza',
  'seafood',
  'sushi',
  'vegan',
];

Widget _harness(Locale locale) {
  return ProviderScope(
    overrides: [
      // Avoids touching Supabase entirely — this test is purely about
      // layout, not data fetching.
      allCuisinesProvider.overrideWith((ref) => Stream.value(_cuisines)),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const CuisineInterestScreen(isOnboarding: true),
    ),
  );
}

Future<void> _pumpAt(WidgetTester tester, Size size, Locale locale) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_harness(locale));
  // Let the entrance stagger animation run to completion.
  await tester.pumpAndSettle(const Duration(milliseconds: 800));
}

void main() {
  final sizes = <String, Size>{
    'small phone (iPhone SE / 320dp-class Android)': const Size(320, 568),
    'medium phone (iPhone 12/13/14)': const Size(390, 844),
    'large phone (Pro Max / large Android)': const Size(430, 932),
    'tablet / unfolded': const Size(768, 1024),
    // Short viewport (e.g. a phone with a big keyboard/nav bar eating
    // vertical space) — the shape of layout that breaks first when
    // height gets tight.
    'short viewport (landscape-ish)': const Size(640, 320),
  };

  for (final locale in const [Locale('en'), Locale('ka')]) {
    for (final entry in sizes.entries) {
      testWidgets('[${locale.languageCode}] no overflow and one-line names on '
          '${entry.key} (${entry.value})', (tester) async {
        await _pumpAt(tester, entry.value, locale);

        expect(tester.takeException(), isNull);

        final l10n = lookupAppLocalizations(locale);
        for (final cuisine in _cuisines) {
          final label = cuisineLabel(l10n, cuisine);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: label.length),
              )
              .map((box) => box.top)
              .toSet();
          expect(
            lines.length,
            1,
            reason: '"$label" should fit on one line inside its pill',
          );
        }
      });
    }
  }

  testWidgets('pills stop widening on a tablet and center', (tester) async {
    await _pumpAt(tester, const Size(1024, 1366), const Locale('en'));

    expect(tester.takeException(), isNull);
    // 560 wide, centered on a 1024 screen: 232..792.
    final wrap = tester.getRect(find.byType(Wrap));
    expect(wrap.left, greaterThanOrEqualTo(232));
    expect(
      wrap.right,
      lessThanOrEqualTo(792),
      reason: 'The pills should stay inside the centered, capped column',
    );
  });

  testWidgets('title and pills scroll together, not a fixed header', (
    tester,
  ) async {
    // Short enough that the header + pills definitely can't all fit
    // without scrolling — proves the title is inside the same
    // Scrollable as the pills rather than pinned in a fixed block above
    // them (which would just clip/overflow here instead).
    await _pumpAt(tester, const Size(360, 400), const Locale('en'));

    expect(tester.takeException(), isNull);

    final titleFinder = find.text('What do you love to eat?');
    expect(titleFinder, findsOneWidget);
    expect(
      find.ancestor(of: titleFinder, matching: find.byType(Scrollable)),
      findsOneWidget,
      reason: 'The title should live inside the same scrollable as the pills',
    );
  });
}
