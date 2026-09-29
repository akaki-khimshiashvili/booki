import 'package:booki/features/auth/presentation/providers/auth_provider.dart';
import 'package:booki/features/booking/presentation/screens/bookings_overview_screen.dart';
import 'package:booki/features/favorites/presentation/screens/favorites_screen.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _asGuest(Widget screen) => ProviderScope(
  overrides: [currentUserIdProvider.overrideWith((ref) => null)],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: screen,
  ),
);

void main() {
  testWidgets('guest sees a sign-in prompt on Favorites, not a list', (
    tester,
  ) async {
    await tester.pumpWidget(_asGuest(const FavoritesScreen()));
    await tester.pump();

    expect(find.text('Your favorites live here'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('guest sees a sign-in prompt on Bookings, not a list', (
    tester,
  ) async {
    await tester.pumpWidget(_asGuest(const BookingsOverviewScreen()));
    await tester.pump();

    expect(find.text('Your bookings live here'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
  });
}
