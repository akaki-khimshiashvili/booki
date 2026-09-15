// test/tbilisi_time_test.dart
//
// Booking times must render in Georgia's own time regardless of what
// timezone the viewing device is set to -- see tbilisi_time.dart's doc
// comment for the bug this guards against (booki-partner and booki
// disagreeing by the device's offset from Georgia).
import 'package:flutter_test/flutter_test.dart';
import 'package:booki/core/utils/tbilisi_time.dart';

void main() {
  group('toTbilisi / formatTbilisiClock', () {
    test('a UTC instant is shown 4 hours ahead, in Georgia time', () {
      final utc = DateTime.utc(2026, 9, 11, 12, 0); // 12:00 UTC
      expect(formatTbilisiClock(utc), '16:00');
    });

    test('rolls into the next Georgia-local day when the UTC hour is late enough', () {
      final utc = DateTime.utc(2026, 9, 11, 21, 30); // 21:30 UTC -> 01:30 next day in Georgia
      final tbilisi = toTbilisi(utc);
      expect(tbilisi.day, 12);
      expect(formatTbilisiClock(utc), '01:30');
    });

    test('is unaffected by the DateTime being passed as already-UTC vs not -- always +4h from the real UTC instant', () {
      final utc = DateTime.utc(2026, 9, 11, 8, 15);
      final sameInstantLocalFlagged = utc.toLocal(); // same instant, different .isUtc flag
      expect(formatTbilisiClock(utc), formatTbilisiClock(sameInstantLocalFlagged));
    });
  });

  group('tbilisiNow', () {
    test('is local-tagged (isUtc == false), not UTC-tagged', () {
      // booking_window.dart builds every same-day DateTime it needs
      // (closing time, each bookable slot) with the plain local
      // constructor (DateTime(...), never .utc(...)) -- see
      // _timeToday/bookableTimeSlots. tbilisiNow() has to match that tag,
      // or comparing "now" against those drifts by the device's real UTC
      // offset -- see this function's own doc comment for the exact bug
      // that caused: a venue reading "closed" at 3pm Georgia time when it
      // doesn't actually close until 8pm.
      expect(tbilisiNow().isUtc, isFalse);
    });

    test("its fields are Georgia's wall-clock reading, not the device's own", () {
      final expected = toTbilisi(DateTime.now());
      final actual = tbilisiNow();
      expect(actual.year, expected.year);
      expect(actual.month, expected.month);
      expect(actual.day, expected.day);
      expect(actual.hour, expected.hour);
      // minute/second deliberately not compared -- both calls read the
      // real clock a beat apart, which would be flaky right at a minute
      // boundary.
    });
  });

  group('fromTbilisiWallClock', () {
    test('reverses a wall-clock reading back to the real instant it represents', () {
      final utc = DateTime.utc(2026, 9, 11, 12, 0); // 12:00 UTC == 16:00 Georgia
      final utcTaggedWallClock = toTbilisi(utc); // Georgia fields, tagged UTC
      expect(fromTbilisiWallClock(utcTaggedWallClock), utc);

      // Reads fields regardless of the input's own tag, so this holds
      // whether the wall-clock value came in UTC-tagged (toTbilisi's own
      // output) or local-tagged (tbilisiNow()'s) -- exactly the two shapes
      // it's actually fed in this app.
      final localTaggedWallClock = DateTime(
        utcTaggedWallClock.year,
        utcTaggedWallClock.month,
        utcTaggedWallClock.day,
        utcTaggedWallClock.hour,
        utcTaggedWallClock.minute,
      );
      expect(fromTbilisiWallClock(localTaggedWallClock), utc);
    });
  });
}
