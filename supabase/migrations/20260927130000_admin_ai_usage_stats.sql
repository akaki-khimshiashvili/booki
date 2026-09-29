-- AI assistant usage for the admin dashboard, one row per Asia/Tbilisi day
-- with any activity. The dashboard rolls these up into weeks and months.
--
-- user_messages counts every message a diner sent to the assistant
-- (chat_messages, role = 'user'), so it covers the full history. Cost only
-- exists from the day ai_usage tracking started (see the booki repo's
-- 20260927120000_ai_usage_tracking.sql): tracked_replies is how many replies
-- in that day have a cost, which is what cost per message divides by.

create or replace function public.get_ai_usage_stats()
returns table (
  day date,
  user_messages integer,
  tracked_replies integer,
  prompt_tokens bigint,
  cached_tokens bigint,
  completion_tokens bigint,
  cost_usd numeric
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
  )
  select
    coalesce(msgs.d, usage.d),
    coalesce(msgs.n, 0),
    coalesce(usage.n, 0),
    coalesce(usage.p, 0),
    coalesce(usage.c, 0),
    coalesce(usage.o, 0),
    coalesce(usage.cost, 0)
  from msgs
  full join usage on usage.d = msgs.d
  order by 1;
end;
$function$;

revoke all on function public.get_ai_usage_stats() from public, anon;
grant execute on function public.get_ai_usage_stats() to authenticated;
