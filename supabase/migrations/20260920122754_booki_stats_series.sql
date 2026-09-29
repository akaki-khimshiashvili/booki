-- Day-by-day series for the owner dashboard's graphs: one row per
-- calendar day (Asia/Tbilisi) for the last p_days days ending today, with
-- zeros for days that have no logged Booki activity. venue_booki_daily_stats
-- is sparse (no row on a quiet day), and a chart that silently skipped those
-- days would draw a misleading x-axis, so the gaps are filled here.
-- Owner-only, same as the other stats RPCs. Capped at 90 days.
create or replace function public.get_booki_stats_series(
  p_venue_id uuid,
  p_days integer
)
returns table (
  stat_date date,
  visited_guests integer,
  income numeric
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 90);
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
    v_today - g.n,
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric
  from generate_series(0, v_days - 1) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = v_today - g.n
  order by g.n desc;
end;
$$;

grant execute on function public.get_booki_stats_series(uuid, integer) to authenticated;
