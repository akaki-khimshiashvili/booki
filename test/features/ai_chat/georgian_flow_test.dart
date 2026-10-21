import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/presentation/widgets/ai_rating_prompt.dart';
import 'package:booki/features/ai_chat/presentation/widgets/chat_booking_form_sheet.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected text comes from the translations themselves, so rewording a
// Georgian string doesn't break the test, only a missing translation does.
final _ka = lookupAppLocalizations(const Locale('ka'));

Widget _inKa(Widget child) => MaterialApp(
  locale: const Locale('ka'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('booking form is fully Georgian', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _inKa(
        ChatBookingFormSheet(
          venueTitle: 'Baho',
          seats: Future.value([
            const BookableSeatShape(
              types: {'outdoor'},
              capacityMin: 1,
              capacityMax: 6,
            ),
            const BookableSeatShape(
              types: {'window'},
              capacityMin: 1,
              capacityMax: 6,
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_ka.bookFormTitle), findsOneWidget);
    expect(find.text(_ka.bookFormRequired), findsNWidgets(2));
    expect(find.text(_ka.bookFormOptional), findsNWidgets(2));
    expect(find.text(_ka.bookFormNow), findsOneWidget);
    expect(find.text(chatSeatLabel(_ka, 'outdoor')), findsOneWidget);
    expect(find.text(_ka.bookFormSubmit), findsOneWidget);
    expect(find.text(_ka.bookFormLiveSeats), findsOneWidget);
    expect(find.text('Find my table'), findsNothing);
  });

  testWidgets('rating prompt is fully Georgian', (tester) async {
    await tester.pumpWidget(
      _inKa(
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AiRatingPrompt(
              visible: true,
              thanked: false,
              onRate: (_) {},
              onDismiss: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_ka.aiRatingQuestion), findsOneWidget);
    expect(find.text(_ka.aiRatingBad), findsOneWidget);
    expect(find.text(_ka.aiRatingFine), findsOneWidget);
    expect(find.text(_ka.aiRatingGreat), findsOneWidget);
  });
}
