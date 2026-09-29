-- Owner dashboard, part 4: period comparison, monthly goal, and the
-- analytics behind the Insights tab (busiest times, response time, most
-- pre-ordered dishes, new vs returning guests) plus month statements.
--
-- Everything here is owner-only and read from the same definition of a
-- "Booki reservation" the daily log uses: a booking a diner made in the
-- app (user_id set -- staff "Mark Booked" entries have none) that the
-- venue accepted (confirmed / completed / no_show). All days are
-- Asia/Tbilisi calendar days.

-- 1. Closed months are immutable. Once a month has its snapshot, the
-- trigger-driven refresh leaves that month's daily rows alone, so a
-- statement (and its daily breakdown) can never drift from the frozen
-- monthly total.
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
  if exists (
    select 1 from public.venue_booki_monthly_stats ms
    where ms.venue_id = p_venue_id
      and ms.month_start = date_trunc('month', p_day::timestamp)::date
  ) then
    return;
  end if;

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

-- 2. Monthly income goal: one recurring target per venue.
create table public.venue_booki_goals (
  venue_id uuid primary key references public.venues(id) on delete cascade,
  monthly_income_target numeric(12, 2) not null check (monthly_income_target > 0),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null default auth.uid()
);

alter table public.venue_booki_goals enable row level security;

create policy "Owners can manage their venue's Booki goal"
  on public.venue_booki_goals for all
  using (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_booki_goals.venue_id
        and vs.user_id = auth.uid()
        and vs.role = 'owner'
    )
  )
  with check (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_booki_goals.venue_id
        and vs.user_id = auth.uid()
        and vs.role = 'owner'
    )
  );

-- 3. Summary now also carries the equal-length period right before each
-- window (today vs yesterday, last 7 vs the 7 before, ...) so the UI can
-- show a change. The all-time row has no previous period.
drop function if exists public.get_booki_stats_summary(uuid);

create function public.get_booki_stats_summary(p_venue_id uuid)
returns table (
  period_key text,
  reservations integer,
  visited_guests integer,
  income numeric,
  prev_reservations integer,
  prev_visited_guests integer,
  prev_income numeric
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
    coalesce(sum(s.reservations) filter (where s.stat_date > v_today - w.span), 0)::integer,
    coalesce(sum(s.visited_guests) filter (where s.stat_date > v_today - w.span), 0)::integer,
    coalesce(sum(s.income) filter (where s.stat_date > v_today - w.span), 0)::numeric,
    coalesce(sum(s.reservations) filter (where s.stat_date <= v_today - w.span), 0)::integer,
    coalesce(sum(s.visited_guests) filter (where s.stat_date <= v_today - w.span), 0)::integer,
    coalesce(sum(s.income) filter (where s.stat_date <= v_today - w.span), 0)::numeric
  from (values ('day', 1), ('week', 7), ('two_weeks', 14), ('month', 30))
       as w(period, span)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date > v_today - 2 * w.span
   and s.stat_date <= v_today
  group by w.period, w.span
  union all
  select
    'all'::text,
    coalesce(sum(a.reservations), 0)::integer,
    coalesce(sum(a.visited_guests), 0)::integer,
    coalesce(sum(a.income), 0)::numeric,
    0,
    0,
    0::numeric
  from public.venue_booki_daily_stats a
  where a.venue_id = p_venue_id;
end;
$$;

grant execute on function public.get_booki_stats_summary(uuid) to authenticated;

-- 4. Busiest times: Booki reservations by weekday (0 = Monday) and hour
-- of the reservation's start, over the last p_days days up to today.
create or replace function public.get_booki_busiest_times(p_venue_id uuid, p_days integer)
returns table (
  weekday_index integer,
  hour_of_day integer,
  reservation_count integer,
  guest_count integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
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
    ((extract(dow from (b.start_time at time zone 'Asia/Tbilisi'))::integer + 6) % 7),
    extract(hour from (b.start_time at time zone 'Asia/Tbilisi'))::integer,
    count(*)::integer,
    coalesce(sum(b.party_size), 0)::integer
  from public.bookings b
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and b.status in ('confirmed', 'completed', 'no_show')
    and (b.start_time at time zone 'Asia/Tbilisi')::date > v_today - v_days
    and (b.start_time at time zone 'Asia/Tbilisi')::date <= v_today
  group by 1, 2
  order by 1, 2;
end;
$$;

grant execute on function public.get_booki_busiest_times(uuid, integer) to authenticated;

-- 5. Response time: how long a person on the team took to answer Booki
-- requests made in the period. Automatic seat-conflict declines (same
-- timestamp as the accept that caused them) and requests nobody
-- answered (diner cancelled) are left out -- neither reflects staff speed.
-- Also reports requests waiting right now.
create or replace function public.get_booki_response_stats(p_venue_id uuid, p_days integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
  v_result jsonb;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  with answered as (
    select greatest(extract(epoch from (b.responded_at - b.created_at)), 0) as secs
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.responded_at is not null
      and b.responded_by is not null
      and coalesce(b.decline_reason, '') <> 'seat_conflict'
      and (b.created_at at time zone 'Asia/Tbilisi')::date > v_today - v_days
  ),
  waiting as (
    select count(*) as n,
           max(extract(epoch from (now() - b.created_at))) as oldest
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.status = 'pending'
      and b.end_time > now()
  )
  select jsonb_build_object(
    'answered', (select count(*) from answered),
    'avg_seconds', (select avg(secs) from answered),
    'median_seconds', (select percentile_cont(0.5) within group (order by secs) from answered),
    'buckets', jsonb_build_object(
      'under_2m', (select count(*) filter (where secs < 120) from answered),
      'm2_5', (select count(*) filter (where secs >= 120 and secs < 300) from answered),
      'm5_15', (select count(*) filter (where secs >= 300 and secs < 900) from answered),
      'm15_60', (select count(*) filter (where secs >= 900 and secs < 3600) from answered),
      'over_60m', (select count(*) filter (where secs >= 3600) from answered)
    ),
    'pending_count', (select n from waiting),
    'oldest_pending_seconds', (select oldest from waiting)
  ) into v_result;

  return v_result;
end;
$$;

grant execute on function public.get_booki_response_stats(uuid, integer) to authenticated;

-- 6. Most pre-ordered dishes on accepted Booki reservations (upcoming
-- ones included -- a pre-order is demand whether or not the visit has
-- happened yet). Items the venue flagged unavailable are excluded.
create or replace function public.get_booki_top_dishes(
  p_venue_id uuid,
  p_days integer,
  p_limit integer
)
returns table (
  dish_label text,
  total_quantity integer,
  order_count integer,
  order_value numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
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
    bi.dish_name,
    sum(bi.quantity)::integer,
    count(distinct bi.booking_id)::integer,
    sum(coalesce(bi.unit_price, 0) * bi.quantity)::numeric
  from public.booking_items bi
  join public.bookings b on b.id = bi.booking_id
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and b.status in ('confirmed', 'completed')
    and not bi.unavailable
    and (b.start_time at time zone 'Asia/Tbilisi')::date > v_today - v_days
  group by bi.dish_name
  order by 2 desc, 3 desc, 1
  limit least(greatest(p_limit, 1), 50);
end;
$$;

grant execute on function public.get_booki_top_dishes(uuid, integer, integer) to authenticated;

-- 7. New vs returning guests. "Returning" = the guest already had a
-- reservation at this venue before the period began. Also the top
-- returning guests (2+ reservations up to today) with their last visit.
create or replace function public.get_booki_guest_insights(p_venue_id uuid, p_days integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_from date := (now() at time zone 'Asia/Tbilisi')::date - least(greatest(p_days, 1), 730);
  v_result jsonb;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  with res as (
    select b.user_id as guest_id,
           (b.start_time at time zone 'Asia/Tbilisi')::date as visit_day
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.status in ('confirmed', 'completed', 'no_show')
  ),
  in_period as (
    select distinct r.guest_id
    from res r
    where r.visit_day > v_from and r.visit_day <= v_today
  ),
  returning_guests as (
    select ip.guest_id
    from in_period ip
    where exists (
      select 1 from res r where r.guest_id = ip.guest_id and r.visit_day <= v_from
    )
  ),
  top_guests as (
    select ip.guest_id,
           count(*) as visits,
           max(r.visit_day) as last_visit
    from in_period ip
    join res r on r.guest_id = ip.guest_id and r.visit_day <= v_today
    group by ip.guest_id
    having count(*) >= 2
    order by count(*) desc, max(r.visit_day) desc
    limit 5
  )
  select jsonb_build_object(
    'total', (select count(*) from in_period),
    'returning', (select count(*) from returning_guests),
    'top', coalesce(
      (select jsonb_agg(
         jsonb_build_object(
           'name', nullif(btrim(p.full_name), ''),
           'visits', t.visits,
           'last_visit', t.last_visit
         ) order by t.visits desc, t.last_visit desc)
       from top_guests t
       left join public.profiles p on p.id = t.guest_id),
      '[]'::jsonb)
  ) into v_result;

  return v_result;
end;
$$;

grant execute on function public.get_booki_guest_insights(uuid, integer) to authenticated;

-- 8. Month statement: one row per day of the month up to today
-- (zero-filled), for CSV/PDF export. is_closed = the month has its frozen
-- snapshot, i.e. these figures are final.
create or replace function public.get_booki_month_statement(
  p_venue_id uuid,
  p_month_start date
)
returns table (
  stat_date date,
  reservations integer,
  visited_guests integer,
  income numeric,
  is_closed boolean
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_month date := date_trunc('month', p_month_start::timestamp)::date;
  v_last date;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if v_month > date_trunc('month', v_today::timestamp)::date then
    raise exception 'month is in the future';
  end if;
  if v_month < date '2020-01-01' then
    raise exception 'month is out of range';
  end if;

  v_last := least(((v_month + interval '1 month')::date - 1), v_today);

  return query
  select
    v_month + g.n,
    coalesce(s.reservations, 0),
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric,
    exists (
      select 1 from public.venue_booki_monthly_stats ms
      where ms.venue_id = p_venue_id and ms.month_start = v_month
    )
  from generate_series(0, v_last - v_month) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = v_month + g.n
  order by g.n;
end;
$$;

grant execute on function public.get_booki_month_statement(uuid, date) to authenticated;
