-- AI Metrics additions: which venues Booki AI recommends most, and the
-- diners' "How is Booki AI doing?" ratings (ai_chat_ratings, created in the
-- booki repo's 20260927140000_ai_chat_ratings.sql).

-- get_ai_usage_stats gains rating counts per day, so the dashboard can roll
-- them into the same days / weeks / months. The return type changes, so the
-- function is dropped and recreated.
drop function if exists public.get_ai_usage_stats();

create function public.get_ai_usage_stats()
returns table (
  day date,
  user_messages integer,
  tracked_replies integer,
  prompt_tokens bigint,
  cached_tokens bigint,
  completion_tokens bigint,
  cost_usd numeric,
  rating_bad integer,
  rating_fine integer,
  rating_great integer
)
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if not public.is_admin() then
    raise exception 'not authorized';
  end if;

  return query
  with msgs as (
    select (m.created_at at time zone 'Asia/Tbilisi')::date as d, count(*)::integer as n
    from public.chat_messages m
    where m.role = 'user'
    group by 1
  ),
  usage as (
    select
      (u.created_at at time zone 'Asia/Tbilisi')::date as d,
      count(*)::integer as n,
      sum(u.prompt_tokens)::bigint as p,
      sum(u.cached_tokens)::bigint as c,
      sum(u.completion_tokens)::bigint as o,
      sum(u.cost_usd) as cost
    from public.ai_usage u
    group by 1
  ),
  ratings as (
    select
      (r.created_at at time zone 'Asia/Tbilisi')::date as d,
      (count(*) filter (where r.rating = 'bad'))::integer as bad,
      (count(*) filter (where r.rating = 'fine'))::integer as fine,
      (count(*) filter (where r.rating = 'great'))::integer as great
    from public.ai_chat_ratings r
    group by 1
  ),
  days as (
    select msgs.d from msgs
    union select usage.d from usage
    union select ratings.d from ratings
  )
  select
    days.d,
    coalesce(msgs.n, 0),
    coalesce(usage.n, 0),
    coalesce(usage.p, 0),
    coalesce(usage.c, 0),
    coalesce(usage.o, 0),
    coalesce(usage.cost, 0),
    coalesce(ratings.bad, 0),
    coalesce(ratings.fine, 0),
    coalesce(ratings.great, 0)
  from days
  left join msgs on msgs.d = days.d
  left join usage on usage.d = days.d
  left join ratings on ratings.d = days.d
  order by 1;
end;
$function$;

revoke all on function public.get_ai_usage_stats() from public, anon;
grant execute on function public.get_ai_usage_stats() to authenticated;

-- Venues ranked by how often Booki AI recommended them: every assistant reply
-- stores the venues it showed as cards (chat_messages.recommended_venue_ids),
-- so each appearance there is one suggestion. last_30_days uses Tbilisi days.
create or replace function public.get_ai_venue_suggestions(p_limit integer default 10)
returns table (
  venue_id uuid,
  title text,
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
  select
    s.vid,
    coalesce(v.title, 'Deleted venue'),
    count(*)::integer,
    (count(*) filter (where s.created_at >= v_cutoff))::integer,
    count(distinct s.conversation_id)::integer,
    count(distinct c.user_id)::integer,
    max(s.created_at)
  from (
    select m.conversation_id, m.created_at, unnest(m.recommended_venue_ids) as vid
    from public.chat_messages m
    where m.role = 'assistant' and m.recommended_venue_ids is not null
  ) s
  left join public.venues v on v.id = s.vid
  left join public.chat_conversations c on c.id = s.conversation_id
  group by s.vid, v.title
  order by 3 desc, 4 desc, 2
  limit greatest(p_limit, 1);
end;
$function$;

revoke all on function public.get_ai_venue_suggestions(integer) from public, anon;
grant execute on function public.get_ai_venue_suggestions(integer) to authenticated;
