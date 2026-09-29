import 'package:booki/core/utils/phone_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizePhoneNumber', () {
    test('local Georgian mobile gets +995', () {
      expect(normalizePhoneNumber('555 12 34 56'), '+995555123456');
      expect(normalizePhoneNumber('0555-123-456'), '+995555123456');
    });

    test('Georgian number with country code, with or without +', () {
      expect(normalizePhoneNumber('+995 555 123 456'), '+995555123456');
      expect(normalizePhoneNumber('995555123456'), '+995555123456');
      expect(normalizePhoneNumber('00995555123456'), '+995555123456');
    });

    test('foreign numbers with a + are kept', () {
      expect(normalizePhoneNumber('+44 7911 123456'), '+447911123456');
    });

    test('rejects what cannot be a mobile number', () {
      expect(normalizePhoneNumber(''), isNull);
      expect(normalizePhoneNumber('12345'), isNull);
      expect(normalizePhoneNumber('abc'), isNull);
      // Georgian landline (Tbilisi 032…), not a mobile.
      expect(normalizePhoneNumber('+995 32 212 3456'), isNull);
      expect(normalizePhoneNumber('555 12 34'), isNull);
    });
  });
}
