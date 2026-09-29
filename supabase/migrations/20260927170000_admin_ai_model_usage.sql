-- Which OpenAI models (and which steps of answering a message) Booki AI's
-- spend goes to, one row per Asia/Tbilisi day × model × step. Reads the
-- per-call costs the ai_usage trigger stores (booki repo's
-- 20260927160000_ai_usage_per_call_cost.sql). The dashboard rolls these up
-- into today / this week / this month / all time.

create or replace function public.get_ai_model_usage()
returns table (
  day date,
  model text,
  step text,
  calls integer,
  replies integer,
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
  select
    (u.created_at at time zone 'Asia/Tbilisi')::date,
    c->>'model',
    -- "round1 (fallback)" is still round 1, just answered by the fallback model.
    regexp_replace(c->>'step', ' \(fallback\)$', ''),
    count(*)::integer,
    count(distinct u.id)::integer,
    sum((c->>'prompt')::bigint)::bigint,
    sum((c->>'cached')::bigint)::bigint,
    sum((c->>'completion')::bigint)::bigint,
    sum(coalesce((c->>'cost')::numeric, 0))
  from public.ai_usage u
  cross join lateral jsonb_array_elements(u.calls) c
  group by 1, 2, 3
  order by 1, 2, 3;
end;
$function$;

revoke all on function public.get_ai_model_usage() from public, anon;
grant execute on function public.get_ai_model_usage() to authenticated;
