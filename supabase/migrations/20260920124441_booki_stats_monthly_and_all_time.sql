-- Owner dashboard, part 3: all-time totals and saved month-end totals.
--
-- Month-end totals: venue_booki_monthly_stats holds one frozen row per
-- venue per closed calendar month (Asia/Tbilisi), summed from the daily
-- log by a pg_cron job on the 1st. A closed month is a statement: it is
-- written once and never recomputed, so a later correction to a daily
-- row doesn't silently rewrite a month already reported. Until a month
-- is closed (the current month, or one the job hasn't reached yet) the
-- log computes it live from the daily rows and flags it in_progress.

create table public.venue_booki_monthly_stats (
  venue_id uuid not null references public.venues(id) on delete cascade,
  month_start date not null,
  reservations integer not null default 0,
  visited_guests integer not null default 0,
  income numeric(12, 2) not null default 0,
  closed_at timestamptz not null default now(),
  primary key (venue_id, month_start)
);

alter table public.venue_booki_monthly_stats enable row level security;

-- Owner-only, read-only from the client; written only by close_booki_months.
create policy "Owners can view their venue's monthly Booki stats"
  on public.venue_booki_monthly_stats for select
  using (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_booki_monthly_stats.venue_id
        and vs.user_id = auth.uid()
        and vs.role = 'owner'
    )
  );

-- First day of the month that is still "open". A month only becomes
-- closable 6 hours after it ends: a restaurant can still be releasing a
-- late-night table after midnight, and that reservation belongs to the
-- month it started in. (Same reasoning as the 06:05 schedule below.)
create or replace function public.booki_month_close_cutoff()
returns date
language sql
stable
set search_path = public
as $$
  select date_trunc('month', (now() at time zone 'Asia/Tbilisi') - interval '6 hours')::date;
$$;

-- Freezes every closable month that has daily activity and no snapshot
-- yet. Idempotent and never overwrites an existing snapshot.
create or replace function public.close_booki_months(p_venue_id uuid default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.venue_booki_monthly_stats
    (venue_id, month_start, reservations, visited_guests, income)
  select
    s.venue_id,
    date_trunc('month', s.stat_date::timestamp)::date,
    sum(s.reservations)::integer,
    sum(s.visited_guests)::integer,
    sum(s.income)::numeric
  from public.venue_booki_daily_stats s
  where s.stat_date < public.booki_month_close_cutoff()
    and (p_venue_id is null or s.venue_id = p_venue_id)
  group by s.venue_id, date_trunc('month', s.stat_date::timestamp)::date
  on conflict (venue_id, month_start) do nothing;
end;
$$;

-- Internal only: clients must not trigger closes.
revoke all on function public.close_booki_months(uuid) from public, anon, authenticated;

-- 06:05 Asia/Tbilisi on the 1st = 02:05 UTC (pg_cron runs in UTC).
select cron.schedule(
  'close-booki-months',
  '5 2 1 * *',
  'select public.close_booki_months();'
);

-- Headline numbers: the four rolling windows plus an all-time row.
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
  union all
  select
    'all'::text,
    coalesce(sum(a.reservations), 0)::integer,
    coalesce(sum(a.visited_guests), 0)::integer,
    coalesce(sum(a.income), 0)::numeric
  from public.venue_booki_daily_stats a
  where a.venue_id = p_venue_id;
end;
$$;

grant execute on function public.get_booki_stats_summary(uuid) to authenticated;

-- The log now also says which period is still open (contains today, or
-- an unclosed month), and monthly rows come from the frozen snapshots
-- where they exist. Return shape changed (in_progress), so drop first.
drop function if exists public.get_booki_stats_log(uuid, text, integer, integer);

create function public.get_booki_stats_log(
  p_venue_id uuid,
  p_granularity text,
  p_limit integer,
  p_offset integer
)
returns table (
  period_start date,
  reservations integer,
  visited_guests integer,
  income numeric,
  in_progress boolean
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_cutoff date := public.booki_month_close_cutoff();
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

  if p_granularity = 'month' then
    return query
    select
      m.month_start,
      m.res,
      m.vis,
      m.inc,
      m.month_start >= v_cutoff
    from (
      select ms.month_start as month_start,
             ms.reservations as res,
             ms.visited_guests as vis,
             ms.income as inc
      from public.venue_booki_monthly_stats ms
      where ms.venue_id = p_venue_id
      union all
      select date_trunc('month', s.stat_date::timestamp)::date,
             sum(s.reservations)::integer,
             sum(s.visited_guests)::integer,
             sum(s.income)::numeric
      from public.venue_booki_daily_stats s
      where s.venue_id = p_venue_id
        and not exists (
          select 1 from public.venue_booki_monthly_stats ms2
          where ms2.venue_id = p_venue_id
            and ms2.month_start = date_trunc('month', s.stat_date::timestamp)::date
        )
      group by 1
    ) m
    order by m.month_start desc
    limit least(greatest(p_limit, 1), 100)
    offset greatest(p_offset, 0);
    return;
  end if;

  return query
  select
    d.period,
    d.res,
    d.vis,
    d.inc,
    d.period = date_trunc(p_granularity, v_today::timestamp)::date
  from (
    select date_trunc(p_granularity, s.stat_date::timestamp)::date as period,
           sum(s.reservations)::integer as res,
           sum(s.visited_guests)::integer as vis,
           sum(s.income)::numeric as inc
    from public.venue_booki_daily_stats s
    where s.venue_id = p_venue_id
    group by 1
  ) d
  order by d.period desc
  limit least(greatest(p_limit, 1), 100)
  offset greatest(p_offset, 0);
end;
$$;

grant execute on function public.get_booki_stats_log(uuid, text, integer, integer) to authenticated;
