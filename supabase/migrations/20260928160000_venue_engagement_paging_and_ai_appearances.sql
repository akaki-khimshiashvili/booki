-- 1. Admin Listing Clicks page loads venues a page at a time ("Show more")
--    instead of every venue at once; the all-venue totals get their own
--    function, which can also count platform-wide unique visitors properly
--    (a sum of per-venue uniques would count one diner several times).
-- 2. Admin AI Metrics "Most suggested venues" lists every venue -- ones
--    Booki AI never suggested show as 0 -- a page at a time.
-- 3. Owners (and admins) get their own venue's AI chat appearances: how
--    often Booki AI showed the venue as a card in chat, and to how many
--    different diners, today / last 7 / last 30 days / all time plus a
--    daily / weekly / monthly log. Same shape as the listing-click
--    functions (20260928140000_venue_listing_clicks.sql).
--
-- An "appearance" is one assistant reply whose recommended_venue_ids
-- contains the venue -- the same unit get_ai_venue_suggestions counts.
-- Unique diners are distinct chat_conversations.user_id. Tbilisi days.

-- Per-venue lookups use `recommended_venue_ids @> array[venue]`.
create index if not exists chat_messages_recommended_venue_ids_idx
  on public.chat_messages using gin (recommended_venue_ids)
  where role = 'assistant';

-- ---- 1. Admin listing clicks, paged -----------------------------------------

drop function if exists public.get_admin_venue_listing_clicks();

create function public.get_admin_venue_listing_clicks(
  p_limit integer default 10,
  p_offset integer default 0
)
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
  order by 8 desc, 10 desc, v.title, v.id
  limit least(greatest(p_limit, 1), 100)
  offset greatest(p_offset, 0);
end;
$$;

revoke all on function public.get_admin_venue_listing_clicks(integer, integer) from public, anon;
grant execute on function public.get_admin_venue_listing_clicks(integer, integer) to authenticated;

-- All venues together. Unique visitors here are distinct users across the
-- whole platform, not a sum of the per-venue figures.
create or replace function public.get_admin_listing_click_totals()
returns table (
  venue_count integer,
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
    select c.user_id, (c.clicked_at at time zone 'Asia/Tbilisi')::date as d
    from public.venue_listing_clicks c
  )
  select
    (select count(*) from public.venues)::integer,
    count(*) filter (where cl.d = v_today)::integer,
    count(distinct cl.user_id) filter (where cl.d = v_today)::integer,
    count(*) filter (where cl.d > v_today - 7)::integer,
    count(distinct cl.user_id) filter (where cl.d > v_today - 7)::integer,
    count(*) filter (where cl.d > v_today - 30)::integer,
    count(distinct cl.user_id) filter (where cl.d > v_today - 30)::integer,
    count(*)::integer,
    count(distinct cl.user_id)::integer
  from clicks cl;
end;
$$;

revoke all on function public.get_admin_listing_click_totals() from public, anon;
grant execute on function public.get_admin_listing_click_totals() to authenticated;

-- ---- 2. Admin AI suggestions: every venue, paged ----------------------------

drop function if exists public.get_ai_venue_suggestions(integer);

create function public.get_ai_venue_suggestions(
  p_limit integer default 10,
  p_offset integer default 0
)
returns table (
  venue_id uuid,
  title text,
  is_active boolean,
  times_suggested integer,
  last_30_days integer,
  conversations integer,
  diners integer,
  last_suggested_at timestamptz
)
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_cutoff timestamptz :=
    ((now() at time zone 'Asia/Tbilisi')::date - 29)::timestamp at time zone 'Asia/Tbilisi';
begin
  if not public.is_admin() then
    raise exception 'not authorized';
  end if;

  return query
  with s as (
    select m.conversation_id, m.created_at, unnest(m.recommended_venue_ids) as vid
    from public.chat_messages m
    where m.role = 'assistant' and m.recommended_venue_ids is not null
  ),
  agg as (
    select
      s.vid,
      count(*)::integer as n,
      (count(*) filter (where s.created_at >= v_cutoff))::integer as n30,
      count(distinct s.conversation_id)::integer as convs,
      count(distinct c.user_id)::integer as users,
      max(s.created_at) as last_at
    from s
    left join public.chat_conversations c on c.id = s.conversation_id
    group by s.vid
  )
  select
    coalesce(v.id, agg.vid),
    coalesce(v.title::text, 'Deleted venue'),
    coalesce(v.is_active, false),
    coalesce(agg.n, 0),
    coalesce(agg.n30, 0),
    coalesce(agg.convs, 0),
    coalesce(agg.users, 0),
    agg.last_at
  from public.venues v
  full join agg on agg.vid = v.id
  order by 4 desc, 5 desc, 2, 1
  limit least(greatest(p_limit, 1), 100)
  offset greatest(p_offset, 0);
end;
$function$;

revoke all on function public.get_ai_venue_suggestions(integer, integer) from public, anon;
grant execute on function public.get_ai_venue_suggestions(integer, integer) to authenticated;

-- ---- 3. One venue's AI chat appearances (owner or admin) --------------------

create or replace function public.get_venue_ai_appearance_summary(p_venue_id uuid)
returns table (
  period_key text,
  appearances integer,
  unique_diners integer,
  prev_appearances integer,
  prev_unique_diners integer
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
  with hits as (
    select c.user_id, (m.created_at at time zone 'Asia/Tbilisi')::date as d
    from public.chat_messages m
    left join public.chat_conversations c on c.id = m.conversation_id
    where m.role = 'assistant'
      and m.recommended_venue_ids @> array[p_venue_id]
  ),
  periods(key, days, ord) as (
    values ('day', 1, 1), ('week', 7, 2), ('month', 30, 3)
  )
  select
    p.key,
    count(h.d) filter (where h.d > v_today - p.days)::integer,
    count(distinct h.user_id) filter (where h.d > v_today - p.days)::integer,
    count(h.d) filter (where h.d <= v_today - p.days)::integer,
    count(distinct h.user_id) filter (where h.d <= v_today - p.days)::integer
  from periods p
  left join hits h
    on h.d > v_today - 2 * p.days and h.d <= v_today
  group by p.key, p.ord
  union all
  select 'all', count(*)::integer, count(distinct h.user_id)::integer, 0, 0
  from hits h;
end;
$$;

revoke all on function public.get_venue_ai_appearance_summary(uuid) from public, anon;
grant execute on function public.get_venue_ai_appearance_summary(uuid) to authenticated;

create or replace function public.get_venue_ai_appearance_log(
  p_venue_id uuid,
  p_granularity text,
  p_limit integer,
  p_offset integer
)
returns table (
  period_start date,
  appearances integer,
  unique_diners integer,
  in_progress boolean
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

  if p_granularity not in ('day', 'week', 'month') then
    raise exception 'invalid granularity';
  end if;

  return query
  select
    x.ps,
    count(*)::integer,
    count(distinct x.uid)::integer,
    x.ps = date_trunc(p_granularity, v_today::timestamp)::date
  from (
    select
      date_trunc(p_granularity, (m.created_at at time zone 'Asia/Tbilisi'))::date as ps,
      c.user_id as uid
    from public.chat_messages m
    left join public.chat_conversations c on c.id = m.conversation_id
    where m.role = 'assistant'
      and m.recommended_venue_ids @> array[p_venue_id]
  ) x
  group by x.ps
  order by x.ps desc
  limit least(greatest(p_limit, 1), 200)
  offset greatest(p_offset, 0);
end;
$$;

revoke all on function public.get_venue_ai_appearance_log(uuid, text, integer, integer) from public, anon;
grant execute on function public.get_venue_ai_appearance_log(uuid, text, integer, integer) to authenticated;
