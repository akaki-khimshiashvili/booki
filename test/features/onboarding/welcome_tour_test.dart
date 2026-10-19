import 'package:booki/core/providers/onboarding_provider.dart';
import 'package:booki/features/auth/presentation/providers/auth_provider.dart';
import 'package:booki/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:booki/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _localized(Widget home, {List<Override> overrides = const []}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('first launch', () {
    testWidgets('a fresh install, signed out, opens on the welcome tour', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        _localized(
          const OnboardingGate(),
          overrides: [
            authStateProvider.overrideWith((ref) => const Stream.empty()),
            currentUserIdProvider.overrideWith((ref) => null),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Welcome to Booki'), findsOneWidget);
    });

    test('finishing the tour is remembered across app launches', () async {
      SharedPreferences.setMockInitialValues({});
      final firstLaunch = ProviderContainer();
      addTearDown(firstLaunch.dispose);
      firstLaunch.read(onboardingSeenProvider);
      await Future<void>.delayed(Duration.zero);
      expect(firstLaunch.read(onboardingSeenProvider), isFalse);

      await firstLaunch.read(onboardingSeenProvider.notifier).markSeen();

      final secondLaunch = ProviderContainer();
      addTearDown(secondLaunch.dispose);
      secondLaunch.read(onboardingSeenProvider);
      await Future<void>.delayed(Duration.zero);
      expect(secondLaunch.read(onboardingSeenProvider), isTrue);
    });
  });

  group('the tour itself', () {
    Future<List<OnboardingExit>> open(WidgetTester tester) async {
      final exits = <OnboardingExit>[];
      await tester.pumpWidget(
        _localized(OnboardingScreen(onFinished: exits.add)),
      );
      await tester.pumpAndSettle();
      return exits;
    }

    testWidgets('Skip leaves straight away', (tester) async {
      final exits = await open(tester);
      await tester.tap(find.text('Skip'));
      expect(exits, [OnboardingExit.skip]);
    });

    testWidgets('Next walks all five pages, then Get started opens sign-up', (
      tester,
    ) async {
      final exits = await open(tester);
      for (final title in [
        'Great food, effortlessly found',
        'Just tell Booki AI',
        'Browse & book in taps',
        'Ready when you are',
      ]) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }
      // Skip fades out on the last page — just the two ways in.
      expect(find.text('Skip').hitTestable(), findsNothing);
      expect(exits, isEmpty);

      await tester.tap(find.text('Get started'));
      expect(exits, [OnboardingExit.signUp]);
    });

    testWidgets('the last page also offers log-in for existing accounts', (
      tester,
    ) async {
      final exits = await open(tester);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Already have an account? Log in'));
      expect(exits, [OnboardingExit.logIn]);
    });
  });
}
