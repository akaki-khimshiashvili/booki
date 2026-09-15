-- Supports multiple bookings per seat per day with a fixed turnover rule
-- (see lib/core/utils/booking_window.dart's bookingDuration/
-- isBookingSlotAvailable for the actual rule), and lets venue staff see
-- who booked a seat well enough to actually reach them.

-- ---------------------------------------------------------------------------
-- profiles.phone: optional, diner-entered (see the app's Settings screen).
-- Nothing backfills this for existing profiles -- it's simply null until a
-- diner sets it themselves. booki-partner's seat dialog shows it when
-- present, falls back to "no phone on file" otherwise.
-- ---------------------------------------------------------------------------
alter table public.profiles add column phone text;

-- ---------------------------------------------------------------------------
-- get_seat_booking_windows: replaces get_pending_seat_windows with a
-- broader version -- pending AND confirmed windows, not just pending.
-- Needed for two things now instead of one:
--  1. (as before) letting a diner browsing seats see "someone's already
--     asked for this one around this time" before they request it.
--  2. the new 3-hour-turnover rule itself: checking whether a candidate
--     booking would leave a too-short (but nonzero) gap against another
--     booking on the same seat needs to see confirmed bookings' windows
--     too, not just pending ones -- a confirmed booking blocks exactly as
--     much real time as a pending one does.
-- Still the same minimal, privacy-preserving shape as before: which seat,
-- which status, and the time window -- never who.
-- ---------------------------------------------------------------------------
drop function if exists public.get_pending_seat_windows(uuid);

create or replace function public.get_seat_booking_windows(p_venue_id uuid)
returns table (seat_id uuid, status text, start_time timestamptz, end_time timestamptz)
language sql
stable
security definer
set search_path to 'public'
as $$
  select seat_id, status::text, start_time, end_time
  from public.bookings
  where venue_id = p_venue_id
    and status in ('pending', 'confirmed')
    and end_time >= now();
$$;
