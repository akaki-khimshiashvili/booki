-- Unifies manually-entered (walk-in/phone) bookings into the same
-- `bookings` table app-sourced ones already live in, instead of a single
-- set of guest fields directly on `seats`. That old shape could only ever
-- hold one manual booking at a time, which is exactly what was blocking
-- two real things:
--  1. Staff couldn't add a *second* manual booking to a seat that already
--     had one (app-sourced or manual) for a different time -- there was
--     nowhere to put it. Staff aren't held to the app's own 3-hour
--     turnover rule here (see mark_seat_booked_manually below) -- they
--     know their own floor and schedule.
--  2. A manually-booked seat's time was invisible to
--     get_seat_booking_windows (it only ever read `bookings`), so a diner
--     browsing the booki app just saw "unavailable" with no time -- and,
--     worse, the app-side conflict check in createBooking couldn't see it
--     either, so a diner could request a seat a manual walk-in already had.
-- Folding manual bookings into `bookings` fixes both at once, and for
-- free: every bit of multi-booking UI already built for app bookings
-- (per-row release, expandable order/phone, the seat tile's "+N") now
-- just works for manual ones too, since they're the same kind of row.

alter table public.bookings alter column user_id drop not null;

-- Set only for a manual booking (user_id is null) -- the walk-in/phone
-- guest's name/number staff typed in, standing in for the profile lookup
-- an app booking gets instead.
alter table public.bookings add column guest_name text;
alter table public.bookings add column guest_phone text;

alter table public.bookings
  add constraint bookings_user_or_guest_check
  check (user_id is not null or guest_name is not null);

-- One-time backfill: the single manual booking that existed under the old
-- seats.manual_guest_* shape (Kaki khimsh, seat "103") becomes a real
-- `bookings` row here, then those now-unused columns on that seat are
-- cleared. Nothing else reads or writes manual_guest_name/
-- manual_guest_phone/manual_booked_for from this point on -- kept as
-- columns (not dropped) purely to avoid an unnecessary destructive schema
-- change for three columns nothing references anymore.
insert into public.bookings (
  venue_id, seat_id, user_id, guest_name, guest_phone,
  start_time, end_time, status, responded_at
)
select
  s.venue_id, s.id, null, s.manual_guest_name, s.manual_guest_phone,
  s.manual_booked_for, s.manual_booked_for + interval '3 hours', 'confirmed', now()
from public.seats s
where s.manual_guest_name is not null;

update public.seats
set manual_guest_name = null, manual_guest_phone = null, manual_booked_for = null
where manual_guest_name is not null;

-- Replaces the old direct seats.manual_guest_* write with an insert into
-- `bookings` -- same shape as an app booking except user_id is null and
-- guest_name/guest_phone carry who it's for instead. Deliberately runs no
-- overlap/turnover check the way the app's own createBooking does: staff
-- already know their floor, so this trusts their judgment rather than
-- refusing a booking they can plainly see fits.
-- The old version returned void; Postgres won't let CREATE OR REPLACE
-- change a function's return type, so the old signature is dropped first.
drop function if exists public.mark_seat_booked_manually(uuid, text, text, timestamptz);

create function public.mark_seat_booked_manually(
  p_seat_id uuid,
  p_guest_name text,
  p_guest_phone text,
  p_start_time timestamptz
)
returns uuid
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_venue_id uuid;
  v_seat_name text;
  v_booking_id uuid;
begin
  select venue_id, name into v_venue_id, v_seat_name
    from public.seats where id = p_seat_id;

  if v_venue_id is null then
    raise exception 'seat not found';
  end if;

  if not exists (
    select 1 from public.venue_staff
    where venue_id = v_venue_id and user_id = auth.uid()
  ) then
    raise exception 'not authorized for this venue';
  end if;

  insert into public.bookings (
    venue_id, seat_id, user_id, guest_name, guest_phone,
    start_time, end_time, status, responded_at, responded_by
  ) values (
    v_venue_id, p_seat_id, null, p_guest_name, nullif(p_guest_phone, ''),
    p_start_time, p_start_time + interval '3 hours', 'confirmed', now(), auth.uid()
  )
  returning id into v_booking_id;

  update public.seats
  set status = 'reserved',
      status_updated_at = now(),
      status_updated_by = auth.uid()
  where id = p_seat_id;

  insert into public.booking_activity_log (
    venue_id, seat_id, seat_name, customer_name,
    event_type, actor_id, occurred_at, start_time
  ) values (
    v_venue_id, p_seat_id, v_seat_name, p_guest_name,
    'confirmed', auth.uid(), now(), p_start_time
  );

  return v_booking_id;
end;
$$;
