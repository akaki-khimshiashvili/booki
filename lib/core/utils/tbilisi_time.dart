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

/// Georgia's current wall-clock date/time, as calendar fields meant to be
/// read directly (.year/.month/.day/.hour/.minute/...) -- e.g. to decide
/// "what slots should the picker generate for today" the same way
/// DateTime.now() usually would, just not tied to whatever zone the
/// device itself happens to be set to (see this file's own doc comment
/// for the bug that caused -- booking_window.dart's whole same-day
/// scheduling pipeline, and everything built from its output, silently
/// assumed the device's clock *was* Georgia's).
///
/// This is NOT a real instant -- never compare it against a genuine UTC
/// timestamp (a booking's start/end time, say) with
/// isBefore/isAfter/difference/etc. It exists purely to be read field by
/// field, or passed to something like booking_window.dart that itself
/// only ever reads fields off whatever "now" it's given -- and, crucially,
/// builds *its own* same-day DateTimes (closing time, each bookable slot)
/// with the plain local constructor (`DateTime(...)`, never `.utc(...)`),
/// so this has to come back local-tagged too. [toTbilisi] alone returns a
/// UTC-tagged result (deliberately, for [formatTbilisiClock]'s use, which
/// never compares it against anything) -- reusing that here directly
/// mismatched tags with booking_window.dart's own local-tagged DateTimes,
/// so on any device not already sitting at Georgia's own UTC+4 offset,
/// comparing the two (e.g. "now" against today's closing time) drifted by
/// exactly the gap between the device's real offset and Georgia's --
/// misreading a plainly-open venue as closed, or the reverse. Re-tagging
/// the same field values as local below fixes that: every DateTime this
/// whole same-day pipeline builds then agrees on one shared (if not
/// physically real) frame of reference, so relative comparisons within it
/// hold regardless of the device's actual timezone. Convert a wall-clock
/// DateTime built from its fields back to a real instant with
/// [fromTbilisiWallClock].
DateTime tbilisiNow() {
  final t = toTbilisi(DateTime.now());
  return DateTime(
    t.year,
    t.month,
    t.day,
    t.hour,
    t.minute,
    t.second,
    t.millisecond,
    t.microsecond,
  );
}

/// The reverse of building a wall-clock DateTime from Georgia calendar
/// fields (e.g. a slot booking_window.dart generated from
/// [tbilisiNow]'s fields, or a diner's own picker selection) -- the real
/// UTC instant it actually represents. Reads [wallClock]'s fields
/// directly regardless of its own .isUtc flag (it's meaningless here --
/// this function is exactly how a "just field values, no real timezone"
/// DateTime like that gets turned into one), then applies Georgia's fixed
/// +4 offset -- the numeric mirror of [toTbilisi], and of booki-partner's
/// own tbilisiTimeTodayIso (see its booking-activity.ts). Use this
/// instead of .toUtc() for any wall-clock DateTime from this app's own
/// booking flow -- .toUtc() would (wrongly) apply the *device's* own
/// timezone instead of Georgia's fixed one.
DateTime fromTbilisiWallClock(DateTime wallClock) => DateTime.utc(
  wallClock.year,
  wallClock.month,
  wallClock.day,
  wallClock.hour,
  wallClock.minute,
  wallClock.second,
  wallClock.millisecond,
  wallClock.microsecond,
).subtract(tbilisiUtcOffset);
