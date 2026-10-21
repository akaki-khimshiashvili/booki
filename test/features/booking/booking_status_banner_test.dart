import 'package:booki/features/booking/data/booking_model.dart';
import 'package:booki/features/booking/presentation/providers/booking_provider.dart';
import 'package:booki/features/booking/presentation/widgets/seat_detail_sheet.dart';
import 'package:booki/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected text comes from the translations themselves, so rewording a
// Georgian string doesn't break the test, only a missing translation does.
final _ka = lookupAppLocalizations(const Locale('ka'));

Booking _booking(String status) => Booking(
  id: 'b1',
  seatId: 's1',
  venueId: 'v1',
  partySize: 3,
  startTime: DateTime.utc(2026, 9, 27, 14),
  status: status,
);

Future<void> _pump(WidgetTester tester, String status, Locale locale) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bookingStatusProvider(
          'b1',
        ).overrideWith((ref) => Stream.value(_booking(status))),
        bookingItemsProvider('b1').overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: BookingStatusBanner(
            bookingId: 'b1',
            seatName: '101',
            venueTitle: 'Baho',
            embedded: true,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('pending (English): names the venue and offers cancel', (
    tester,
  ) async {
    await _pump(tester, 'pending', const Locale('en'));
    expect(find.text('Request sent'), findsOneWidget);
    expect(
      find.text('Waiting for Baho to confirm your table.'),
      findsOneWidget,
    );
    expect(find.text('Cancel request'), findsOneWidget);
  });

  testWidgets('pending (Georgian): same, fully translated', (tester) async {
    await _pump(tester, 'pending', const Locale('ka'));
    expect(find.text(_ka.bookingStatusPendingTitle), findsOneWidget);
    expect(find.text(_ka.bookingStatusPendingSubtitle('Baho')), findsOneWidget);
    expect(find.text(_ka.cancelRequestButton), findsOneWidget);
    expect(find.text('Request sent'), findsNothing);
  });

  testWidgets('confirmed: no cancel button, seat named', (tester) async {
    await _pump(tester, 'confirmed', const Locale('en'));
    expect(find.text('Table confirmed'), findsOneWidget);
    expect(find.text('101 is reserved for you.'), findsOneWidget);
    expect(find.text('Cancel request'), findsNothing);
  });

  testWidgets('declined (Georgian)', (tester) async {
    await _pump(tester, 'cancelled', const Locale('ka'));
    expect(find.text('მოთხოვნა უარყოფილია'), findsOneWidget);
    expect(find.text('მოთხოვნის გაუქმება'), findsNothing);
  });
}
