-- The owner dashboard's new Visibility tab shows listing clicks and AI chat
-- appearances side by side in one daily / weekly / monthly log, so the two
-- separate log functions are replaced by one that merges them by period.
-- A period is listed when either metric had activity in it; paging then
-- stays consistent across both. The per-metric summary functions are
-- unchanged and still used for the headline cards.
--
-- Same definitions as 20260928140000 / 20260928160000: Tbilisi days, weeks
-- start Monday, owner or platform admin only.

create or replace function public.get_venue_visibility_log(
  p_venue_id uuid,
  p_granularity text,
  p_limit integer,
  p_offset integer
)
returns table (
  period_start date,
  presses integer,
  unique_visitors integer,
  ai_appearances integer,
  ai_unique_diners integer,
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
  with clicks as (
    select
      date_trunc(p_granularity, (c.clicked_at at time zone 'Asia/Tbilisi'))::date as ps,
      count(*)::integer as n,
      count(distinct c.user_id)::integer as u
    from public.venue_listing_clicks c
    where c.venue_id = p_venue_id
    group by 1
  ),
  ai as (
    select
      date_trunc(p_granularity, (m.created_at at time zone 'Asia/Tbilisi'))::date as ps,
      count(*)::integer as n,
      count(distinct cv.user_id)::integer as u
    from public.chat_messages m
    left join public.chat_conversations cv on cv.id = m.conversation_id
    where m.role = 'assistant'
      and m.recommended_venue_ids @> array[p_venue_id]
    group by 1
  )
  select
    coalesce(clicks.ps, ai.ps),
    coalesce(clicks.n, 0),
    coalesce(clicks.u, 0),
    coalesce(ai.n, 0),
    coalesce(ai.u, 0),
    coalesce(clicks.ps, ai.ps) = date_trunc(p_granularity, v_today::timestamp)::date
  from clicks
  full join ai on ai.ps = clicks.ps
  order by 1 desc
  limit least(greatest(p_limit, 1), 200)
  offset greatest(p_offset, 0);
end;
$$;

revoke all on function public.get_venue_visibility_log(uuid, text, integer, integer) from public, anon;
grant execute on function public.get_venue_visibility_log(uuid, text, integer, integer) to authenticated;

drop function if exists public.get_venue_listing_click_log(uuid, text, integer, integer);
drop function if exists public.get_venue_ai_appearance_log(uuid, text, integer, integer);
