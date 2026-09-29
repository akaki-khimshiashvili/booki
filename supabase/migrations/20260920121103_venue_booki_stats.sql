-- Owner dashboard: what the Booki app brought the venue, logged per day.
--
-- Definitions (all per Asia/Tbilisi calendar day of the reservation's
-- start_time, i.e. the day the guests come):
--   * A "Booki reservation" is a booking made by a diner in the app
--     (user_id is set -- staff "Mark Booked" entries have no user_id and
--     are excluded) that the venue accepted: confirmed, completed or
--     no_show. Pending / cancelled don't count.
--   * visited_guests = people on reservations staff marked completed.
--   * income = value of the food pre-ordered through Booki (booking_items,
--     skipping items flagged unavailable) on completed reservations.
--     Booki has no payment step, so pre-orders are the only real money
--     data there is.
--
-- venue_booki_daily_stats is the saved log: one row per venue per active
-- day, kept current by triggers that recompute the affected day from the
-- source tables (idempotent, so it can't drift). Weekly and monthly
-- figures are SUMs over these daily rows -- nothing is stored twice.

create table public.venue_booki_daily_stats (
  venue_id uuid not null references public.venues(id) on delete cascade,
  stat_date date not null,
  reservations integer not null default 0,
  visited_guests integer not null default 0,
  income numeric(12, 2) not null default 0,
  updated_at timestamptz not null default now(),
  primary key (venue_id, stat_date)
);

alter table public.venue_booki_daily_stats enable row level security;

-- Owner-only, read-only from the client. No insert/update/delete policy:
-- rows are only ever written by the SECURITY DEFINER functions below.
create policy "Owners can view their venue's Booki stats"
  on public.venue_booki_daily_stats for select
  using (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_booki_daily_stats.venue_id
        and vs.user_id = auth.uid()
        and vs.role = 'owner'
    )
  );

-- Recomputes one venue-day from the source tables. Zero-activity days
-- have no row, so the table stays sparse.
create or replace function public.refresh_booki_daily_stats(p_venue_id uuid, p_day date)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_reservations integer;
  v_visited integer;
  v_income numeric;
begin
  select
    count(*) filter (where b.status in ('confirmed', 'completed', 'no_show')),
    coalesce(sum(b.party_size) filter (where b.status = 'completed'), 0)
  into v_reservations, v_visited
  from public.bookings b
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and (b.start_time at time zone 'Asia/Tbilisi')::date = p_day;

  select coalesce(sum(coalesce(bi.unit_price, 0) * bi.quantity), 0)
  into v_income
  from public.booking_items bi
  join public.bookings b on b.id = bi.booking_id
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and b.status = 'completed'
    and not bi.unavailable
    and (b.start_time at time zone 'Asia/Tbilisi')::date = p_day;

  if v_reservations = 0 and v_income = 0 then
    delete from public.venue_booki_daily_stats s
    where s.venue_id = p_venue_id and s.stat_date = p_day;
  else
    insert into public.venue_booki_daily_stats
      (venue_id, stat_date, reservations, visited_guests, income, updated_at)
    values
      (p_venue_id, p_day, v_reservations, v_visited, v_income, now())
    on conflict (venue_id, stat_date) do update
      set reservations = excluded.reservations,
          visited_guests = excluded.visited_guests,
          income = excluded.income,
          updated_at = now();
  end if;
end;
$$;

-- Internal only -- clients must not be able to trigger recomputes.
revoke all on function public.refresh_booki_daily_stats(uuid, date) from public, anon, authenticated;

-- Stats are secondary to bookings: these triggers run inside diners' own
-- booking inserts, so a failure here must never block a booking. Any
-- error is downgraded to a warning.
create or replace function public.trg_booki_stats_from_booking()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  begin
    if tg_op = 'DELETE' then
      if old.user_id is not null then
        perform public.refresh_booki_daily_stats(
          old.venue_id, (old.start_time at time zone 'Asia/Tbilisi')::date);
      end if;
      return old;
    end if;

    if tg_op = 'UPDATE' then
      if (old.venue_id, old.user_id, old.status, old.start_time, old.party_size)
         is not distinct from
         (new.venue_id, new.user_id, new.status, new.start_time, new.party_size) then
        return new;
      end if;
      if old.user_id is not null then
        perform public.refresh_booki_daily_stats(
          old.venue_id, (old.start_time at time zone 'Asia/Tbilisi')::date);
      end if;
    end if;

    if new.user_id is not null then
      perform public.refresh_booki_daily_stats(
        new.venue_id, (new.start_time at time zone 'Asia/Tbilisi')::date);
    end if;
    return new;
  exception when others then
    raise warning 'booki stats refresh (bookings) failed: %', sqlerrm;
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end;
end;
$$;

create or replace function public.trg_booki_stats_from_booking_item()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_booking_id uuid;
  v_venue_id uuid;
  v_start timestamptz;
  v_user_id uuid;
begin
  begin
    if tg_op = 'DELETE' then
      v_booking_id := old.booking_id;
    else
      v_booking_id := new.booking_id;
    end if;

    select b.venue_id, b.start_time, b.user_id
    into v_venue_id, v_start, v_user_id
    from public.bookings b
    where b.id = v_booking_id;

    if found and v_user_id is not null then
      perform public.refresh_booki_daily_stats(
        v_venue_id, (v_start at time zone 'Asia/Tbilisi')::date);
    end if;
  exception when others then
    raise warning 'booki stats refresh (booking_items) failed: %', sqlerrm;
  end;

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create trigger trg_booki_stats_bookings
  after insert or update or delete on public.bookings
  for each row execute function public.trg_booki_stats_from_booking();

create trigger trg_booki_stats_booking_items
  after insert or update or delete on public.booking_items
  for each row execute function public.trg_booki_stats_from_booking_item();

-- Headline numbers: rolling windows ending today (Tbilisi).
create or replace function public.get_booki_stats_summary(p_venue_id uuid)
returns table (
  period_key text,
  reservations integer,
  visited_guests integer,
  income numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    w.period,
    coalesce(sum(s.reservations), 0)::integer,
    coalesce(sum(s.visited_guests), 0)::integer,
    coalesce(sum(s.income), 0)::numeric
  from (values ('day', 1), ('week', 7), ('two_weeks', 14), ('month', 30))
       as w(period, span)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date > v_today - w.span
   and s.stat_date <= v_today
  group by w.period, w.span
  order by w.span;
end;
$$;

grant execute on function public.get_booki_stats_summary(uuid) to authenticated;

-- The log, newest first, at day / week (Mon-Sun) / month granularity,
-- paged with limit/offset so the page can "load more".
create or replace function public.get_booki_stats_log(
  p_venue_id uuid,
  p_granularity text,
  p_limit integer,
  p_offset integer
)
returns table (
  period_start date,
  reservations integer,
  visited_guests integer,
  income numeric
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_granularity not in ('day', 'week', 'month') then
    raise exception 'invalid granularity';
  end if;

  return query
  select
    date_trunc(p_granularity, s.stat_date::timestamp)::date,
    sum(s.reservations)::integer,
    sum(s.visited_guests)::integer,
    sum(s.income)::numeric
  from public.venue_booki_daily_stats s
  where s.venue_id = p_venue_id
  group by 1
  order by 1 desc
  limit least(greatest(p_limit, 1), 100)
  offset greatest(p_offset, 0);
end;
$$;

grant execute on function public.get_booki_stats_log(uuid, text, integer, integer) to authenticated;

-- Backfill from existing bookings.
do $$
declare
  r record;
begin
  for r in
    select distinct b.venue_id as venue_id,
           (b.start_time at time zone 'Asia/Tbilisi')::date as day
    from public.bookings b
    where b.user_id is not null
  loop
    perform public.refresh_booki_daily_stats(r.venue_id, r.day);
  end loop;
end;
$$;
