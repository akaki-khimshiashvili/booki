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
}
