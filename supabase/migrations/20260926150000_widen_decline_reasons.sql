-- bookings.decline_reason only allowed the three staff-side reasons, so
-- two newer writers were rejected by the check constraint:
--   'guest_cancelled' -- the diner cancelled a confirmed booking themselves
--                        (respond_to_booking_reminder, 20260926140000); every
--                        such cancel failed with a constraint violation.
--   'expired'         -- a request the venue never answered, closed by the
--                        midnight release job (20260926130000); would have
--                        failed the whole job the first night one existed.

alter table public.bookings
  drop constraint if exists bookings_decline_reason_check;

alter table public.bookings
  add constraint bookings_decline_reason_check check (
    decline_reason is null
    or decline_reason = any (array[
      'food_unavailable', 'seat_conflict', 'other',
      'guest_cancelled', 'expired'
    ])
  );
