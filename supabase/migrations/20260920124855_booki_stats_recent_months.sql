-- Per-day rows for the owner dashboard's monthly income charts: every
-- calendar day of the current month and the 3 months before it (Asia/
-- Tbilisi), zero-filled -- venue_booki_daily_stats is sparse, and the
-- chart needs every day of the month on its x-axis, including the days
-- still to come in the current month.
--
-- Only these 4 months get a chart; older months live on as the saved
-- monthly totals in the log (get_booki_stats_log, 'month'). The daily
-- rows themselves are kept -- this window is a display rule, not a purge.
--
-- in_progress: the month isn't closed yet (see booki_month_close_cutoff),
-- so its total is still growing. Owner-only, like the other stats RPCs.
create or replace function public.get_booki_stats_recent_months(p_venue_id uuid)
returns table (
  month_start date,
  stat_date date,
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
  v_this_month date := date_trunc('month', v_today::timestamp)::date;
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

  return query
  select
    m.first_day,
    m.first_day + g.n,
    coalesce(s.reservations, 0),
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric,
    m.first_day >= v_cutoff
  from (
    select (v_this_month - make_interval(months => k))::date as first_day
    from generate_series(0, 3) as k
  ) m
  cross join lateral generate_series(
    0, ((m.first_day + interval '1 month')::date - m.first_day) - 1
  ) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = m.first_day + g.n
  order by m.first_day, g.n;
end;
$$;

grant execute on function public.get_booki_stats_recent_months(uuid) to authenticated;
