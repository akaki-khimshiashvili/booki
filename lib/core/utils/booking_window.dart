// lib/core/utils/booking_window.dart
//
// Booking is same-day only (no future dates), and closes off a fixed
// window before the venue actually closes. Pulled out as a plain, testable
// utility since seat_detail_sheet.dart needs both "can I book at all right
// now" and "what times can I pick" derived from the same venue hours.

/// How long before closing a new booking can no longer be started —
/// currently a flat policy value, not per-venue.
const bookingCutoffBeforeClose = Duration(hours: 1);

/// Whether/when a diner can start a booking today, derived from the
/// venue's hours for today (see get_venue_open_status / get_venue_detail).
class BookingWindow {
  /// Whether a booking can be started right now, at all.
  final bool canBookNow;

  /// The latest a booking's start time may be today — the venue's closing
  /// time minus [bookingCutoffBeforeClose] — or null if it has no session
  /// today at all.
  final DateTime? latestStartTime;

  /// The moment the venue actually closes today. Correctly rolls onto the
  /// next calendar day for an overnight session (e.g. open 18:00, close
  /// 02:00) instead of reading as already-past. Null if closed all day.
  final DateTime? closingTime;

  const BookingWindow({
    required this.canBookNow,
    this.latestStartTime,
    this.closingTime,
  });
}

/// [todayOpenTime]/[todayCloseTime] are "HH:MM" or "HH:MM:SS" strings, as
/// returned by get_venue_detail's today_open_time/today_close_time.
BookingWindow computeBookingWindow({
  required DateTime now,
  required bool todayIsClosed,
  required String? todayOpenTime,
  required String? todayCloseTime,
  Duration cutoffBeforeClose = bookingCutoffBeforeClose,
}) {
  if (todayIsClosed || todayCloseTime == null) {
    return const BookingWindow(canBookNow: false);
  }

  final close = _timeToday(now, todayCloseTime);
  final open = todayOpenTime != null ? _timeToday(now, todayOpenTime) : null;
  // close_time <= open_time means this row describes an overnight session
  // (mirrors get_venue_open_status's own "close_time > open_time" branch
  // for same-day vs. overnight). Which calendar day the *actual* closing
  // instant falls on then depends on where `now` sits:
  //  - now is still before today's raw close-time-of-day (e.g. checked at
  //    01:30 with close=02:00) -> we're in the tail end of a session that
  //    began yesterday evening, so it closes today, same date as `now`.
  //  - otherwise (evening, already mid-session, or the daytime gap before
  //    tonight's opening) -> the relevant close is tonight's, which lands
  //    on the following calendar day.
  final isOvernight = open != null && !close.isAfter(open);
  final closing = isOvernight
      ? (now.isBefore(close) ? close : close.add(const Duration(days: 1)))
      : close;

  final latestStart = closing.subtract(cutoffBeforeClose);
  return BookingWindow(
    canBookNow: !now.isAfter(latestStart),
    latestStartTime: latestStart,
    closingTime: closing,
  );
}

/// The entry in [slots] closest to [hour]:[minute] today, or null if
/// [slots] is empty — used to pre-select a time the diner mentioned in
/// chat (e.g. "around 8pm") without ever letting it pick anything outside
/// the already-valid bookable slots computed above (same-day, within the
/// venue's hours and cutoff).
DateTime? nearestSlotToTimeOfDay(
  List<DateTime> slots, {
  required int hour,
  required int minute,
  required DateTime now,
}) {
  if (slots.isEmpty) return null;
  final target = DateTime(now.year, now.month, now.day, hour, minute);
  var nearest = slots.first;
  var nearestDiff = nearest.difference(target).abs();
  for (final slot in slots.skip(1)) {
    final diff = slot.difference(target).abs();
    if (diff < nearestDiff) {
      nearest = slot;
      nearestDiff = diff;
    }
  }
  return nearest;
}

DateTime _timeToday(DateTime now, String hhmmss) {
  final parts = hhmmss.split(':');
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return DateTime(now.year, now.month, now.day, hour, minute);
}

/// Evenly-spaced bookable start times from [now] (rounded up to the next
/// [step], so slots read as clean clock times) through the window's
/// latest start time, inclusive. Empty when nothing lines up on a step —
/// callers should still offer a separate "Now" option alongside this list,
/// since that's always valid whenever [BookingWindow.canBookNow] is true.
List<DateTime> bookableTimeSlots(
  BookingWindow window, {
  required DateTime now,
  Duration step = const Duration(minutes: 30),
}) {
  final latest = window.latestStartTime;
  if (!window.canBookNow || latest == null) return const [];

  final stepMinutes = step.inMinutes;
  final minutesSinceMidnight = now.hour * 60 + now.minute;
  final roundedMinutes =
      ((minutesSinceMidnight ~/ stepMinutes) + 1) * stepMinutes;
  var slot = DateTime(
    now.year,
    now.month,
    now.day,
  ).add(Duration(minutes: roundedMinutes));

  final slots = <DateTime>[];
  while (!slot.isAfter(latest)) {
    slots.add(slot);
    slot = slot.add(step);
  }
  return slots;
}
