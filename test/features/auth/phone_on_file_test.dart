import 'package:booki/features/auth/presentation/providers/auth_provider.dart';
import 'package:booki/features/auth/presentation/screens/complete_profile_screen.dart';
import 'package:booki/features/settings/presentation/providers/profile_provider.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A signed-in diner whose profile is [profile]; tapping "check" runs
/// ensurePhoneOnFile and records what it resolved to.
Future<List<bool>> _pumpSignedIn(
  WidgetTester tester,
  UserProfile profile,
) async {
  final results = <bool>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => 'user-1'),
        userProfileProvider.overrideWith((ref) => Stream.value(profile)),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () async =>
                      results.add(await ensurePhoneOnFile(context)),
                  child: const Text('check'),
                ),
                TextButton(
                  // Two triggers firing together, like the root gate and
                  // openAuthScreen right after a sign-in.
                  onPressed: () {
                    ensurePhoneOnFile(context).then(results.add);
                    ensurePhoneOnFile(context).then(results.add);
                  },
                  child: const Text('check twice'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return results;
}

UserProfile _profile({String? phone}) => UserProfile(
  email: 'ana@example.com',
  firstName: 'Ana',
  lastName: 'Beridze',
  phone: phone,
);

void main() {
  test('hasPhone ignores blank values', () {
    expect(_profile().hasPhone, isFalse);
    expect(_profile(phone: '   ').hasPhone, isFalse);
    expect(_profile(phone: '+995555123456').hasPhone, isTrue);
  });

  testWidgets('a diner with a phone on file goes straight through', (
    tester,
  ) async {
    final results = await _pumpSignedIn(
      tester,
      _profile(phone: '+995555123456'),
    );
    await tester.tap(find.text('check'));
    await tester.pumpAndSettle();

    expect(find.byType(CompleteProfileScreen), findsNothing);
    expect(results, [true]);
  });

  testWidgets('a diner without a phone is asked for one, names prefilled', (
    tester,
  ) async {
    final results = await _pumpSignedIn(tester, _profile());
    await tester.tap(find.text('check'));
    await tester.pumpAndSettle();

    expect(find.byType(CompleteProfileScreen), findsOneWidget);
    expect(find.text('One last step'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Ana'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Beridze'), findsOneWidget);
    // Still waiting on the diner — nothing resolved yet.
    expect(results, isEmpty);
  });

  testWidgets('two triggers at once still show only one screen', (
    tester,
  ) async {
    await _pumpSignedIn(tester, _profile());
    await tester.tap(find.text('check twice'));
    await tester.pumpAndSettle();

    expect(find.byType(CompleteProfileScreen), findsOneWidget);
  });

  testWidgets('the phone screen cannot be backed out of', (tester) async {
    await _pumpSignedIn(tester, _profile());
    await tester.tap(find.text('check'));
    await tester.pumpAndSettle();

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();

    expect(find.byType(CompleteProfileScreen), findsOneWidget);
  });

  testWidgets('the phone number is required and must be a real mobile', (
    tester,
  ) async {
    await _pumpSignedIn(tester, _profile());
    await tester.tap(find.text('check'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Mobile phone is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, '12345');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid mobile number'), findsOneWidget);
    expect(find.byType(CompleteProfileScreen), findsOneWidget);
  });
}
