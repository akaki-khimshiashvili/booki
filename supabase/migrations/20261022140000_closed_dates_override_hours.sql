-- A date a partner closes on the Closed dates calendar (Easter, a holiday,
-- a private event) now closes the venue for that whole day, above its
-- normal weekly hours. Before this, venue_closed_dates was saved but nothing
-- diner-facing read it: the list, the venue page and booking all still
-- showed the venue open (only the AI chat honoured it).
--
-- Three parts:
--   1. venue_is_closed_on(): the one question diners may ask about closed
--      dates. venue_closed_dates stays private (it records which staff
--      member added each date), so this answers yes/no and nothing else.
--   2. get_venue_open_status(): a closed date counts as closed all day, and
--      "next opening" skips closed dates. get_venues, get_venue_detail and
--      the booking sheet all read this function, so they follow.
--   3. A booking on a closed date is refused by the database itself, so no
--      app version or direct request can get one through.
--
-- Dates are Tbilisi calendar dates, the same as the partner calendar.


-- 1. Is the venue closed on this date? -------------------------------------

create or replace function public.venue_is_closed_on(p_venue_id uuid, p_date date)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.venue_closed_dates
    where venue_id = p_venue_id and closed_date = p_date
  );
$$;

revoke all on function public.venue_is_closed_on(uuid, date) from public;
grant execute on function public.venue_is_closed_on(uuid, date)
  to anon, authenticated, service_role;


-- 2. Open status --------------------------------------------------------------
-- The live function (same signature and return columns, so create or
-- replace is enough), with two changes:
--   - today on a closed date: closed, with no hours for today;
--   - next opening: walks forward day by day (up to two weeks) and skips
--     closed dates, instead of only looking at the weekly schedule.

create or replace function public.get_venue_open_status(p_venue_id uuid)
returns table(
  is_open boolean,
  today_open_time time without time zone,
  today_close_time time without time zone,
  today_is_closed boolean,
  next_open_day smallint,
  next_open_time time without time zone
)
language plpgsql
stable
as $$
declare
  v_now timestamp := (now() at time zone 'Asia/Tbilisi');
  v_date date := v_now::date;
  v_dow smallint := extract(dow from v_now)::smallint;
  v_time time := v_now::time;
  v_today record;
  v_day date;
  v_hours record;
begin
  if public.venue_is_closed_on(p_venue_id, v_date) then
    -- Closed for the day, whatever the weekly hours say.
    today_is_closed := true;
    is_open := false;
  else
    select oh.open_time, oh.close_time, oh.is_closed
    into v_today
    from venue_hours oh
    where oh.venue_id = p_venue_id and oh.day_of_week = v_dow;

    if v_today is null then
      today_is_closed := true;
      is_open := false;
    else
      today_open_time := v_today.open_time;
      today_close_time := v_today.close_time;
      today_is_closed := v_today.is_closed;

      if v_today.is_closed or v_today.open_time is null or v_today.close_time is null then
        is_open := false;
      elsif v_today.close_time > v_today.open_time then
        is_open := v_time >= v_today.open_time and v_time < v_today.close_time;
      else
        is_open := v_time >= v_today.open_time or v_time < v_today.close_time;
      end if;
    end if;
  end if;

  if not is_open then
    -- The first open session from now on: later today if it hasn't
    -- started yet, else the next open day that isn't a closed date.
    for i in 0..14 loop
      v_day := v_date + i;
      continue when public.venue_is_closed_on(p_venue_id, v_day);

      select oh.open_time
      into v_hours
      from venue_hours oh
      where oh.venue_id = p_venue_id
        and oh.day_of_week = extract(dow from v_day)::smallint
        and oh.is_closed = false
        and oh.open_time is not null
        and (i > 0 or oh.open_time > v_time);

      if found then
        next_open_day := extract(dow from v_day)::smallint;
        next_open_time := v_hours.open_time;
        exit;
      end if;
    end loop;
  end if;

  return next;
end;
$$;


-- 3. No bookings on a closed date ----------------------------------------------
-- Only diners' own requests (user_id set). Staff marking a seat as taken by
-- hand (mark_seat_booked_manually, user_id null) is the venue's own call,
-- the same exemption the phone and rate-limit checks make. The message
-- starts with "venue_closed" so the app can show it in the diner's language.

create or replace function public.enforce_booking_not_on_closed_date()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.user_id is null then
    return new;
  end if;

  if public.venue_is_closed_on(
    new.venue_id,
    (new.start_time at time zone 'Asia/Tbilisi')::date
  ) then
    raise exception 'venue_closed: this venue is closed on that date';
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_booking_not_on_closed_date on public.bookings;
create trigger enforce_booking_not_on_closed_date
  before insert or update of start_time, venue_id on public.bookings
  for each row execute function public.enforce_booking_not_on_closed_date();
