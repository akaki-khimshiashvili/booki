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

  group('isBookingSlotAvailable', () {
    test('no existing bookings -> always available', () {
      expect(
        isBookingSlotAvailable(DateTime(2026, 9, 11, 12, 0), const []),
        isTrue,
      );
    });

    group('1pm + 5pm (too tight for anything in between)', () {
      // 1pm's own stored end (nothing follows it in isolation) is its
      // plain 2.5h estimate: 3:30pm. The window this leaves for a third
      // booking is [3:30pm, 5pm - 2h] = [3:30pm, 3pm] -- empty, since
      // 3pm is *before* 3:30pm -- so nothing at all fits between them.
      final existing = [
        (DateTime(2026, 9, 11, 13, 0), DateTime(2026, 9, 11, 15, 30)),
        (DateTime(2026, 9, 11, 17, 0), DateTime(2026, 9, 11, 19, 30)),
      ];

      test('3:30pm itself is refused (would leave under 2h before 5pm)', () {
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 15, 30), existing),
          isFalse,
        );
      });

      test(
        '3pm (the naive "2h before 5pm" bound) is refused too (before 1pm is even estimated free)',
        () {
          expect(
            isBookingSlotAvailable(DateTime(2026, 9, 11, 15, 0), existing),
            isFalse,
          );
        },
      );

      test('nothing in the whole 1pm-5pm span works', () {
        for (var hour = 13; hour < 17; hour++) {
          for (final minute in [0, 15, 30, 45]) {
            expect(
              isBookingSlotAvailable(
                DateTime(2026, 9, 11, hour, minute),
                existing,
              ),
              isFalse,
              reason: '$hour:$minute should be refused',
            );
          }
        }
      });
    });

    group('1pm + 8pm (a real window in between)', () {
      // Window is [3:30pm, 6pm] -- 1pm + 2.5h estimate through 8pm - 2h
      // minimum.
      final existing = [
        (DateTime(2026, 9, 11, 13, 0), DateTime(2026, 9, 11, 15, 30)),
        (DateTime(2026, 9, 11, 20, 0), DateTime(2026, 9, 11, 22, 30)),
      ];

      test('3:30pm, the earliest bound -> available', () {
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 15, 30), existing),
          isTrue,
        );
      });

      test(
        'one minute before 3:30pm -> refused (1pm not estimated free yet)',
        () {
          expect(
            isBookingSlotAvailable(DateTime(2026, 9, 11, 15, 29), existing),
            isFalse,
          );
        },
      );

      test(
        '6pm, the latest bound -> available (leaves exactly the 2h minimum before 8pm)',
        () {
          expect(
            isBookingSlotAvailable(DateTime(2026, 9, 11, 18, 0), existing),
            isTrue,
          );
        },
      );

      test('one minute after 6pm -> refused (under 2h left before 8pm)', () {
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 18, 1), existing),
          isFalse,
        );
      });

      test(
        '7:30pm -> clearly refused, nowhere near enough time before 8pm',
        () {
          expect(
            isBookingSlotAvailable(DateTime(2026, 9, 11, 19, 30), existing),
            isFalse,
          );
        },
      );

      test('an hour into the window (4:30pm) -> available', () {
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 16, 30), existing),
          isTrue,
        );
      });
    });

    test('starting inside an existing booking -> refused', () {
      final existing = [
        (DateTime(2026, 9, 11, 13, 0), DateTime(2026, 9, 11, 15, 30)),
      ];
      expect(
        isBookingSlotAvailable(DateTime(2026, 9, 11, 14, 0), existing),
        isFalse,
      );
    });

    test(
      'well after the only existing booking, nothing else around -> available',
      () {
        final existing = [
          (DateTime(2026, 9, 11, 13, 0), DateTime(2026, 9, 11, 15, 30)),
        ];
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 21, 0), existing),
          isTrue,
        );
      },
    );

    test(
      'well before the only existing booking, nothing else around -> available',
      () {
        final existing = [
          (DateTime(2026, 9, 11, 13, 0), DateTime(2026, 9, 11, 15, 30)),
        ];
        expect(
          isBookingSlotAvailable(DateTime(2026, 9, 11, 9, 0), existing),
          isTrue,
        );
      },
    );
  });

  group('bookingEndTime', () {
    test('no existing bookings -> plain estimate (start + 2.5h)', () {
      final end = bookingEndTime(DateTime(2026, 9, 11, 13, 0), const []);
      expect(end, DateTime(2026, 9, 11, 15, 30));
    });

    test(
      'nothing follows soon enough to matter -> still the plain estimate',
      () {
        final existing = [
          (DateTime(2026, 9, 11, 22, 0), DateTime(2026, 9, 12, 0, 30)),
        ];
        final end = bookingEndTime(DateTime(2026, 9, 11, 13, 0), existing);
        expect(end, DateTime(2026, 9, 11, 15, 30));
      },
    );

    test('a following booking inside the estimate window shortens it', () {
      // Starting 5:45pm before an 8pm booking: the plain estimate would
      // run to 8:15pm, past the 8pm booking, so it's capped at 8pm --
      // still >= the 2h minimum (5:45pm-8pm is 2h15m).
      final existing = [
        (DateTime(2026, 9, 11, 20, 0), DateTime(2026, 9, 11, 22, 30)),
      ];
      final end = bookingEndTime(DateTime(2026, 9, 11, 17, 45), existing);
      expect(end, DateTime(2026, 9, 11, 20, 0));
    });

    test('a following booking outside the estimate window has no effect', () {
      final existing = [
        (DateTime(2026, 9, 11, 20, 0), DateTime(2026, 9, 11, 22, 30)),
      ];
      final end = bookingEndTime(DateTime(2026, 9, 11, 13, 0), existing);
      expect(end, DateTime(2026, 9, 11, 15, 30));
    });
  });
}
