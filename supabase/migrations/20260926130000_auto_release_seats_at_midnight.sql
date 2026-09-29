-- Auto-release every seat reservation when the day ends (00:00
-- Asia/Tbilisi). Booking is same-day only (see the app's
-- booking_window.dart), so nothing from a previous day can still be
-- legitimately holding a seat -- but until now only staff pressing
-- "Release" ever freed one, so seats stayed "reserved"/"occupied" for days
-- whenever that was forgotten, and diners saw them as unavailable.
--
-- At midnight, for everything that started before today:
--   confirmed bookings -> 'completed' (same as staff releasing them)
--   pending requests   -> 'cancelled', decline_reason 'expired' (the venue
--                         never answered; the diner app shows its generic
--                         "declined" message for a reason it doesn't know)
--   reserved/occupied seats -> 'available', unless a booking from today
--                         onward still holds them (then they stay reserved).
-- 'out_of_service' is a staff choice, not a reservation, and is left alone.

create or replace function public.release_stale_seat_reservations()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  -- Start of today in Georgia, as a real instant.
  v_day_start timestamptz :=
    date_trunc('day', now() at time zone 'Asia/Tbilisi') at time zone 'Asia/Tbilisi';
begin
  -- responded_at is stamped just before midnight so the activity-log
  -- trigger files these under the day they belong to (which the 00:05
  -- purge then clears), instead of flooding the new day's log with
  -- yesterday's leftovers.
  update public.bookings
  set status = 'completed',
      responded_at = coalesce(responded_at, v_day_start - interval '1 second')
  where status = 'confirmed'
    and start_time < v_day_start;

  update public.bookings
  set status = 'cancelled',
      decline_reason = 'expired',
      responded_at = v_day_start - interval '1 second'
  where status = 'pending'
    and start_time < v_day_start;

  -- status_updated_by stays null: no staff member did this.
  update public.seats s
  set status = 'available',
      status_updated_at = now(),
      status_updated_by = null
  where s.status in ('reserved', 'occupied')
    -- Only seats set on a previous day. At midnight that's all of them;
    -- it just keeps a mid-day run (e.g. applying this migration) from
    -- freeing a walk-in that sat down today.
    and (s.status_updated_at is null or s.status_updated_at < v_day_start)
    and not exists (
      select 1 from public.bookings b
      where b.seat_id = s.id
        and b.status in ('pending', 'confirmed')
        and b.start_time >= v_day_start
    );
end;
$$;

revoke execute on function public.release_stale_seat_reservations() from public, anon, authenticated;

-- 00:00 Asia/Tbilisi = 20:00 UTC the previous day (Georgia is UTC+4 all
-- year; pg_cron runs in UTC). Five minutes before the activity-log purge.
select cron.unschedule('release-stale-seat-reservations')
where exists (
  select 1 from cron.job where jobname = 'release-stale-seat-reservations'
);

select cron.schedule(
  'release-stale-seat-reservations',
  '0 20 * * *',
  $$ select public.release_stale_seat_reservations(); $$
);
