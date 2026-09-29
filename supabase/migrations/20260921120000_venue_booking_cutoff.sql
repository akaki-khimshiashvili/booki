-- How long before closing a venue stops taking reservations, in minutes.
-- One value per venue, applied to every open day: with a 21:00 close and a
-- cutoff of 120, the last reservation time is 19:00. 0 = reservations are
-- accepted right up to closing (the previous behaviour), so existing venues
-- are unaffected. The diner-facing app derives the last bookable time from
-- venue_hours.close_time minus this value.
alter table public.venues
  add column booking_cutoff_minutes integer not null default 0;

alter table public.venues
  add constraint venues_booking_cutoff_minutes_check
    check (booking_cutoff_minutes >= 0 and booking_cutoff_minutes <= 1440);
