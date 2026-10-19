// test/venue_detail_screen_responsive_test.dart
//
// Regression test for the venue detail header's fixed-height overflow bug:
// the old single header block (photo + title + status + rating + cuisine
// pills) was sized by one hand-tuned constant (335px) that assumed a short
// title, a short cuisine list, and the default OS text scale. A long
// title, several cuisines, a longer rating count, or a bigger accessibility
// font-size setting could all push the real content past that budget,
// throwing a "RenderFlex overflowed" error that only showed up on some
// devices/settings — exactly the "hard-coded gap...overflow on some
// devices" bug this pins down, at real device widths and at a larger
// text scale.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/core/providers/locale_provider.dart';
import 'package:booki/features/favorites/data/favorite_repository.dart';
import 'package:booki/features/favorites/presentation/providers/favorites_provider.dart';
import 'package:booki/features/venues/data/venue_detail_model.dart';
import 'package:booki/features/venues/data/venue_review_model.dart';
import 'package:booki/features/venues/presentation/providers/venue_detail_provider.dart';
import 'package:booki/features/venues/presentation/providers/venue_review_provider.dart';
import 'package:booki/features/venues/presentation/screens/venue_detail_screen.dart';
import 'package:booki/features/auth/presentation/providers/auth_provider.dart';

// FavoriteButton watches favoriteIdsProvider, whose real FavoriteRepository
// touches Supabase.instance.client the moment it's constructed (a field
// initializer, before any request is even made) — stub the repository
// instead of the provider itself, so favoriteIdsProvider still runs its
// real FavoriteIdsController (required: StateNotifierProvider.overrideWith
// must return that exact notifier type, not just any compatible one).
class _FakeFavoriteRepository implements FavoriteRepository {
  @override
  Future<Set<String>> fetchFavoriteVenueIds() async => const <String>{};

  @override
  Future<void> addFavorite(String venueId) async {}

  @override
  Future<void> removeFavorite(String venueId) async {}
}

// Deliberately long/many-valued on every axis that used to threaten the
// fixed-height header: a long title, six cuisines (well past the 3-pill
// cap, so the "+N more" pill renders too), and a four-digit review count
// (long enough to threaten the rating row's un-Flexible Text before that
// fix).
final _venue = VenueDetail(
  id: 'v1',
  title: 'The Old Tbilisi Cellar & Traditional Wine House',
  description: 'A cozy cellar restaurant serving Georgian classics.',
  primaryCategory: 'restaurant',
  addressLine: '12 Rustaveli Avenue',
  ratingAvg: 4.7,
  ratingCount: 12345,
  // coverImagePath deliberately left unset elsewhere (no media items
  // below) — keeps VenueMediaItem.url from touching Supabase.
  cuisines: const [
    'georgian',
    'khachapuri',
    'wine_bar',
    'seafood',
    'italian',
    'vegan',
  ],
  districtName: 'Vake',
  isOpen: true,
);

Widget _harness() {
  return ProviderScope(
    overrides: [
      // Avoids touching Supabase entirely — this test is purely about
      // layout, not data fetching.
      venueDetailProvider.overrideWith((ref, id) => Stream.value(_venue)),
      venueMediaProvider.overrideWith((ref, id) => Stream.value(const [])),
      venueDishesProvider.overrideWith((ref, id) => Stream.value(const [])),
      venueReviewsProvider.overrideWith(
        (ref, id) async => const <VenueReview>[],
      ),
      myReviewProvider.overrideWith((ref, id) => null),
      favoriteRepositoryProvider.overrideWith(
        (ref) => _FakeFavoriteRepository(),
      ),
      // A signed-in diner, without a real Supabase session behind it.
      currentUserIdProvider.overrideWith((ref) => 'test-user'),
    ],
    child: MaterialApp(
      supportedLocales: supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const VenueDetailScreen(venueId: 'v1'),
    ),
  );
}

void main() {
  final sizes = <String, Size>{
    'small phone (iPhone SE / 320dp-class Android)': const Size(320, 568),
    'medium phone (iPhone 12/13/14)': const Size(390, 844),
    'large phone (Pro Max / large Android)': const Size(430, 932),
    'tablet / unfolded': const Size(768, 1024),
  };

  for (final entry in sizes.entries) {
    testWidgets('no overflow on ${entry.key} (${entry.value})', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'no overflow on the narrowest phone at a large accessibility text scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      // A common large-but-not-extreme OS accessibility setting — the
      // old fixed-height header's budget was tuned for the default 1.0
      // scale and had no room to spare even there.
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cuisine pills show at most 3 plus a "+N more" pill', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    expect(find.text('+3 more'), findsOneWidget);
  });
}
