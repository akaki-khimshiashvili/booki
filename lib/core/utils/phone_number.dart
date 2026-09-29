// lib/core/utils/phone_number.dart

/// Georgia's country calling code — the default when a number is typed
/// without one.
const String kDefaultDialCode = '+995';

/// Cleans up a typed phone number into one stored format (`+995…`), or
/// returns null when it can't be a real mobile number.
///
/// Accepts what people actually type: spaces, dashes, dots and brackets
/// are ignored; `00` works as an international prefix; a Georgian mobile
/// written locally ("555 12 34 56", with or without a leading 0) gets
/// +995 added. A number that already has a `+` country code is kept as-is
/// if it has a plausible length (8–15 digits, the E.164 range).
String? normalizePhoneNumber(String input) {
  var digits = input.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.isEmpty) return null;

  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';

  if (digits.startsWith('+')) {
    final rest = digits.substring(1);
    if (!RegExp(r'^\d{8,15}$').hasMatch(rest)) return null;
    // A Georgian number must be +995 followed by a 9-digit mobile (5XX…).
    if (rest.startsWith('995') && !RegExp(r'^9955\d{8}$').hasMatch(rest)) {
      return null;
    }
    return '+$rest';
  }

  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  if (digits.startsWith('0')) digits = digits.substring(1);
  // Local Georgian mobile: 9 digits starting with 5.
  if (RegExp(r'^5\d{8}$').hasMatch(digits)) return '$kDefaultDialCode$digits';
  // Typed with the country code but no plus.
  if (RegExp(r'^9955\d{8}$').hasMatch(digits)) return '+$digits';
  return null;
}
