import 'package:booki/features/ai_chat/data/chat_models.dart';
import 'package:booki/features/ai_chat/presentation/widgets/ai_rating_prompt.dart';
import 'package:booki/features/ai_chat/presentation/widgets/chat_booking_form_sheet.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _ka(Widget child) => MaterialApp(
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
      _ka(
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
    expect(find.text('მაგიდის დაჯავშნა'), findsOneWidget);
    expect(find.text('სავალდებულო'), findsNWidgets(2));
    expect(find.text('არასავალდებულო'), findsNWidgets(2));
    expect(find.text('ახლა'), findsOneWidget);
    expect(find.text('გარეთ'), findsOneWidget);
    expect(find.text('მაგიდის მოძებნა'), findsOneWidget);
    expect(find.text('ადგილების ნახვა ახლა'), findsOneWidget);
    expect(find.text('Find my table'), findsNothing);
  });

  testWidgets('rating prompt is fully Georgian', (tester) async {
    await tester.pumpWidget(
      _ka(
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
    expect(find.text('როგორ მუშაობს Booki AI?'), findsOneWidget);
    expect(find.text('ცუდად'), findsOneWidget);
    expect(find.text('ნორმალურად'), findsOneWidget);
    expect(find.text('შესანიშნავად'), findsOneWidget);
  });
}
