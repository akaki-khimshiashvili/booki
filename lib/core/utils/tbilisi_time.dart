// lib/core/utils/tbilisi_time.dart
//
// Every venue in this app is in Georgia, so booking times are shown in
// Georgia's own timezone -- not the viewing device's. Displaying `.toLocal()`
// only ever matched by coincidence, whenever the device's own clock/timezone
// happened to already be set to Georgia; anyone (or any test device/emulator)
// set to a different zone saw a booking time that simply didn't match what
// booki-partner staff actually booked, off by exactly that zone's offset
// from Georgia. Mirrors booki-partner's own BOOKING_TIMEZONE /
// TBILISI_UTC_OFFSET_HOURS (see its src/lib/booking-activity.ts) -- keep
// the two in sync.
//
// Georgia has no DST, so this is always a fixed +4 offset from UTC.
const tbilisiUtcOffset = Duration(hours: 4);

/// [dt] (any DateTime -- UTC, device-local, doesn't matter) as Georgia's
/// own wall-clock instant. The result's own .isUtc is true and its
/// hour/minute/day/etc. fields are Georgia's, not UTC's or the device's --
/// read those fields directly (do not call .toLocal() on the result, that
/// would reapply the device's offset on top of this one).
DateTime toTbilisi(DateTime dt) => dt.toUtc().add(tbilisiUtcOffset);

/// "HH:mm" in Georgia time.
String formatTbilisiClock(DateTime dt) {
  final t = toTbilisi(dt);
  final hour = t.hour.toString().padLeft(2, '0');
  final minute = t.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
