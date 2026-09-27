import 'package:booki/features/ai_chat/presentation/widgets/ai_rating_prompt.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host({
    required bool visible,
    required bool thanked,
    required ValueChanged<AiRating> onRate,
    VoidCallback? onDismiss,
  }) {
    return MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AiRatingPrompt(
              visible: visible,
              thanked: thanked,
              onRate: onRate,
              onDismiss: onDismiss ?? () {},
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('hidden takes no space and shows nothing', (tester) async {
    await tester.pumpWidget(
      host(visible: false, thanked: false, onRate: (_) {}),
    );
    expect(find.text('How is Booki AI doing?'), findsNothing);
  });

  testWidgets('asks, reports the vote, then thanks in the same spot', (
    tester,
  ) async {
    AiRating? voted;
    await tester.pumpWidget(
      host(visible: false, thanked: false, onRate: (r) => voted = r),
    );
    await tester.pumpWidget(
      host(visible: true, thanked: false, onRate: (r) => voted = r),
    );
    await tester.pumpAndSettle();

    expect(find.text('How is Booki AI doing?'), findsOneWidget);
    expect(find.text('Bad'), findsOneWidget);
    expect(find.text('Fine'), findsOneWidget);
    expect(find.text('Great'), findsOneWidget);

    await tester.tap(find.text('Great'));
    expect(voted, AiRating.great);
    expect(voted!.value, 'great');

    await tester.pumpWidget(host(visible: true, thanked: true, onRate: (_) {}));
    await tester.pumpAndSettle();
    expect(find.text('How is Booki AI doing?'), findsNothing);
    expect(find.text('Thanks for the feedback!'), findsOneWidget);

    // Collapses away afterwards.
    await tester.pumpWidget(
      host(visible: false, thanked: true, onRate: (_) {}),
    );
    await tester.pumpAndSettle();
    expect(find.text('Thanks for the feedback!'), findsNothing);
  });

  testWidgets('close button dismisses', (tester) async {
    var dismissed = false;
    await tester.pumpWidget(
      host(
        visible: true,
        thanked: false,
        onRate: (_) {},
        onDismiss: () => dismissed = true,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(dismissed, isTrue);
  });
}
