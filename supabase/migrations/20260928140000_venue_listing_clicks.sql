-- Venue listing clicks: every time a diner taps a venue card in the
-- "Restaurants & Cafes" list of the Booki app. Venues opened from the AI
-- chat, the home screen tiles or anywhere else are NOT logged here -- this
-- measures how the listing itself performs.
--
-- Raw events, not a daily rollup: "unique visitors" over a week or month
-- can't be summed from daily uniques (someone who taps on Monday and on
-- Tuesday is one weekly visitor, not two), so every window is counted
-- straight from the events. The (venue_id, clicked_at) index keeps that
-- cheap at this scale.
--
-- Periods follow the Booki dashboard: Asia/Tbilisi calendar days; "week"
-- and "month" in the summary are the rolling last 7 / 30 days including
-- today; in the log they are calendar weeks (Monday) and months.

create table public.venue_listing_clicks (
  id bigint generated always as identity primary key,
  venue_id uuid not null references public.venues(id) on delete cascade,
  -- Set null (not cascade) on account deletion so the venue's press
  -- history doesn't shrink; that user simply stops counting as a visitor.
  user_id uuid references auth.users(id) on delete set null,
  source text not null default 'category_list',
  clicked_at timestamptz not null default now()
);

create index venue_listing_clicks_venue_time_idx
  on public.venue_listing_clicks (venue_id, clicked_at);

-- No policies: clients never touch the table directly. Writes go through
-- log_venue_listing_click, reads through the owner/admin functions below.
alter table public.venue_listing_clicks enable row level security;

-- Called by the app when a card is tapped. A repeat tap on the same venue
-- by the same user within 5 seconds (double tap, back-and-forth by
-- accident) is ignored so presses aren't inflated.
create or replace function public.log_venue_listing_click(p_venue_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return;
  end if;

  if exists (
    select 1 from public.venue_listing_clicks c
    where c.venue_id = p_venue_id
      and c.user_id = v_user
      and c.clicked_at > now() - interval '5 seconds'
  ) then
    return;
  end if;

  insert into public.venue_listing_clicks (venue_id, user_id)
  select p_venue_id, v_user
  where exists (select 1 from public.venues v where v.id = p_venue_id);
end;
$$;

revoke all on function public.log_venue_listing_click(uuid) from public, anon;
grant execute on function public.log_venue_listing_click(uuid) to authenticated;

-- Headline numbers for one venue: today / last 7 days / last 30 days /
-- all time, each with the equal-length window right before it for the
-- delta badges (zeros for "all"). Owner or platform admin only.
create or replace function public.get_venue_listing_click_summary(p_venue_id uuid)
returns table (
  period_key text,
  presses integer,
  unique_visitors integer,
  prev_presses integer,
  prev_unique_visitors integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  with clicks as (
    select c.user_id, (c.clicked_at at time zone 'Asia/Tbilisi')::date as d
    from public.venue_listing_clicks c
    where c.venue_id = p_venue_id
  ),
  periods(key, days, ord) as (
    values ('day', 1, 1), ('week', 7, 2), ('month', 30, 3)
  )
  select
    p.key,
    count(*) filter (where cl.d > v_today - p.days)::integer,
    count(distinct cl.user_id) filter (where cl.d > v_today - p.days)::integer,
    count(*) filter (where cl.d <= v_today - p.days)::integer,
    count(distinct cl.user_id) filter (where cl.d <= v_today - p.days)::integer
  from periods p
  left join clicks cl
    on cl.d > v_today - 2 * p.days and cl.d <= v_today
  group by p.key, p.ord
  union all
  select 'all', count(*)::integer, count(distinct cl.user_id)::integer, 0, 0
  from clicks cl;
end;
$$;

revoke all on function public.get_venue_listing_click_summary(uuid) from public, anon;
grant execute on function public.get_venue_listing_click_summary(uuid) to authenticated;

-- Paged log for one venue: one row per day, calendar week (starting
-- Monday) or calendar month that had at least one press, newest first.
create or replace function public.get_venue_listing_click_log(
  p_venue_id uuid,
  p_granularity text,
  p_limit integer,
  p_offset integer
)
returns table (
  period_start date,
  presses integer,
  unique_visitors integer,
  in_progress boolean
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_unit text;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  if p_granularity not in ('day', 'week', 'month') then
    raise exception 'invalid granularity';
  end if;
  v_unit := p_granularity;

  return query
  select
    x.ps,
    count(*)::integer,
    count(distinct x.uid)::integer,
    x.ps = date_trunc(v_unit, v_today::timestamp)::date
  from (
    select
      date_trunc(v_unit, (c.clicked_at at time zone 'Asia/Tbilisi'))::date as ps,
      c.user_id as uid
    from public.venue_listing_clicks c
    where c.venue_id = p_venue_id
  ) x
  group by x.ps
  order by x.ps desc
  limit least(greatest(p_limit, 1), 200)
  offset greatest(p_offset, 0);
end;
$$;

revoke all on function public.get_venue_listing_click_log(uuid, text, integer, integer) from public, anon;
grant execute on function public.get_venue_listing_click_log(uuid, text, integer, integer) to authenticated;

-- Admin overview: every venue with its presses and unique visitors today,
-- over the last 7 and 30 days, and all time. Admin only.
create or replace function public.get_admin_venue_listing_clicks()
returns table (
  venue_id uuid,
  venue_title text,
  is_active boolean,
  presses_day integer,
  unique_day integer,
  presses_week integer,
  unique_week integer,
  presses_month integer,
  unique_month integer,
  presses_all integer,
  unique_all integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
begin
  if not public.is_admin() then
    raise exception 'not authorized';
  end if;

  return query
  with clicks as (
    select c.venue_id, c.user_id, (c.clicked_at at time zone 'Asia/Tbilisi')::date as d
    from public.venue_listing_clicks c
  )
  select
    v.id,
    v.title::text,
    v.is_active,
    count(cl.venue_id) filter (where cl.d = v_today)::integer,
    count(distinct cl.user_id) filter (where cl.d = v_today)::integer,
    count(cl.venue_id) filter (where cl.d > v_today - 7)::integer,
    count(distinct cl.user_id) filter (where cl.d > v_today - 7)::integer,
    count(cl.venue_id) filter (where cl.d > v_today - 30)::integer,
    count(distinct cl.user_id) filter (where cl.d > v_today - 30)::integer,
    count(cl.venue_id)::integer,
    count(distinct cl.user_id)::integer
  from public.venues v
  left join clicks cl on cl.venue_id = v.id
  group by v.id, v.title, v.is_active
  order by 8 desc, 10 desc, v.title;
end;
$$;

revoke all on function public.get_admin_venue_listing_clicks() from public, anon;
grant execute on function public.get_admin_venue_listing_clicks() to authenticated;
