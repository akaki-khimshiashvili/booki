// test/booking_window_test.dart
//
// Same-day-only booking, cut off 1 hour before the venue's actual closing
// time — including the overnight case (e.g. open 18:00, closes 02:00).
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/utils/booking_window.dart';

void main() {
  group('computeBookingWindow', () {
    test('closed all day today -> cannot book', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 14, 0),
        todayIsClosed: true,
        todayOpenTime: null,
        todayCloseTime: null,
      );
      expect(window.canBookNow, isFalse);
      expect(window.latestStartTime, isNull);
    });

    test('well before closing -> bookable, cutoff is 1h before close', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 14, 0),
        todayIsClosed: false,
        todayOpenTime: '11:00',
        todayCloseTime: '23:00',
      );
      expect(window.canBookNow, isTrue);
      expect(window.latestStartTime, DateTime(2026, 8, 23, 22, 0));
      expect(window.closingTime, DateTime(2026, 8, 23, 23, 0));
    });

    test('exactly at the 1-hour cutoff -> still bookable', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 22, 0),
        todayIsClosed: false,
        todayOpenTime: '11:00',
        todayCloseTime: '23:00',
      );
      expect(window.canBookNow, isTrue);
    });

    test('inside the last hour before closing -> cannot book', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 22, 30),
        todayIsClosed: false,
        todayOpenTime: '11:00',
        todayCloseTime: '23:00',
      );
      expect(window.canBookNow, isFalse);
    });

    test('already past closing -> cannot book', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 23, 30),
        todayIsClosed: false,
        todayOpenTime: '11:00',
        todayCloseTime: '23:00',
      );
      expect(window.canBookNow, isFalse);
    });

    test(
      'overnight session (open 18:00, closes 02:00) -> closing rolls to the next day',
      () {
        final window = computeBookingWindow(
          now: DateTime(2026, 8, 23, 20, 0),
          todayIsClosed: false,
          todayOpenTime: '18:00',
          todayCloseTime: '02:00',
        );
        expect(window.canBookNow, isTrue);
        expect(window.closingTime, DateTime(2026, 8, 24, 2, 0));
        expect(window.latestStartTime, DateTime(2026, 8, 24, 1, 0));
      },
    );

    test('overnight session: past the 1-hour cutoff after midnight', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 24, 1, 30),
        todayIsClosed: false,
        todayOpenTime: '18:00',
        todayCloseTime: '02:00',
      );
      expect(window.canBookNow, isFalse);
    });

    test(
      'overnight session checked in the daytime gap before tonight opens -> still bookable for tonight, not treated as already-past',
      () {
        final window = computeBookingWindow(
          now: DateTime(2026, 8, 23, 10, 0),
          todayIsClosed: false,
          todayOpenTime: '18:00',
          todayCloseTime: '02:00',
        );
        expect(window.canBookNow, isTrue);
        expect(window.closingTime, DateTime(2026, 8, 24, 2, 0));
      },
    );
  });

  group('bookableTimeSlots', () {
    test('rounds up to the next 30-minute mark and stops at the cutoff', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 18, 7),
        todayIsClosed: false,
        todayOpenTime: '11:00',
        todayCloseTime: '20:00',
      );
      final slots = bookableTimeSlots(
        window,
        now: DateTime(2026, 8, 23, 18, 7),
      );
      expect(slots, [
        DateTime(2026, 8, 23, 18, 30),
        DateTime(2026, 8, 23, 19, 0),
      ]);
    });

    test('empty when the window is closed', () {
      final window = computeBookingWindow(
        now: DateTime(2026, 8, 23, 14, 0),
        todayIsClosed: true,
        todayOpenTime: null,
        todayCloseTime: null,
      );
      final slots = bookableTimeSlots(
        window,
        now: DateTime(2026, 8, 23, 14, 0),
      );
      expect(slots, isEmpty);
    });

    test(
      'can be empty even while still bookable, when nothing lines up before the cutoff (Now still covers it)',
      () {
        final window = computeBookingWindow(
          now: DateTime(2026, 8, 23, 21, 40),
          todayIsClosed: false,
          todayOpenTime: '11:00',
          todayCloseTime: '22:45',
        );
        expect(window.canBookNow, isTrue);
        final slots = bookableTimeSlots(
          window,
          now: DateTime(2026, 8, 23, 21, 40),
        );
        expect(slots, isEmpty);
      },
    );
  });

  group('nearestSlotToTimeOfDay', () {
    test('picks the slot closest to the requested time', () {
      final slots = [
        DateTime(2026, 8, 23, 18, 30),
        DateTime(2026, 8, 23, 19, 0),
        DateTime(2026, 8, 23, 19, 30),
        DateTime(2026, 8, 23, 20, 0),
      ];
      final result = nearestSlotToTimeOfDay(
        slots,
        hour: 19,
        minute: 40,
        now: DateTime(2026, 8, 23, 17, 0),
      );
      expect(result, DateTime(2026, 8, 23, 19, 30));
    });

    test('exact match returns that same slot', () {
      final slots = [
        DateTime(2026, 8, 23, 18, 30),
        DateTime(2026, 8, 23, 19, 0),
      ];
      final result = nearestSlotToTimeOfDay(
        slots,
        hour: 19,
        minute: 0,
        now: DateTime(2026, 8, 23, 17, 0),
      );
      expect(result, DateTime(2026, 8, 23, 19, 0));
    });

    test('requested time before every slot -> earliest slot wins', () {
      final slots = [
        DateTime(2026, 8, 23, 21, 0),
        DateTime(2026, 8, 23, 21, 30),
      ];
      final result = nearestSlotToTimeOfDay(
        slots,
        hour: 12,
        minute: 0,
        now: DateTime(2026, 8, 23, 17, 0),
      );
      expect(result, DateTime(2026, 8, 23, 21, 0));
    });

    test('requested time after every slot -> latest slot wins', () {
      final slots = [
        DateTime(2026, 8, 23, 18, 0),
        DateTime(2026, 8, 23, 18, 30),
      ];
      final result = nearestSlotToTimeOfDay(
        slots,
        hour: 23,
        minute: 0,
        now: DateTime(2026, 8, 23, 17, 0),
      );
      expect(result, DateTime(2026, 8, 23, 18, 30));
    });

    test('no bookable slots -> null, never throws', () {
      final result = nearestSlotToTimeOfDay(
        const [],
        hour: 20,
        minute: 0,
        now: DateTime(2026, 8, 23, 17, 0),
      );
      expect(result, isNull);
    });
  });
}
