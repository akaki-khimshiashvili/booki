-- GPT-6-family models bill tokens written to the prompt cache at 1.25x the
-- normal input rate (a write is not an extra fee: each input token is billed
-- at exactly one of the uncached, cached-read or cache-write rates). The
-- ai-chat function now logs each call's written tokens as "write"; this
-- prices them. Models that don't bill writes use their normal input rate.

alter table public.ai_model_pricing
  add column if not exists cache_write_per_1m numeric;

update public.ai_model_pricing set cache_write_per_1m = case model
  when 'gpt-6-luna' then 0.125
  else input_per_1m
end
where cache_write_per_1m is null;

alter table public.ai_model_pricing
  alter column cache_write_per_1m set not null;

create or replace function public.ai_usage_compute_cost()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  select
    coalesce(jsonb_agg(
      c || jsonb_build_object('cost', coalesce(
        (greatest(
            (c->>'prompt')::numeric
              - coalesce((c->>'cached')::numeric, 0)
              - coalesce((c->>'write')::numeric, 0),
            0) * p.input_per_1m
          + coalesce((c->>'cached')::numeric, 0) * p.cached_input_per_1m
          + coalesce((c->>'write')::numeric, 0) * p.cache_write_per_1m
          + (c->>'completion')::numeric * p.output_per_1m) / 1000000,
        0))
      order by ord
    ), '[]'::jsonb),
    coalesce(sum((c->>'prompt')::integer), 0),
    coalesce(sum((c->>'cached')::integer), 0),
    coalesce(sum((c->>'completion')::integer), 0),
    coalesce(sum((c->>'reasoning')::integer), 0),
    coalesce(array_agg(distinct c->>'model') filter (where p.model is null), '{}')
  into
    new.calls,
    new.prompt_tokens,
    new.cached_tokens,
    new.completion_tokens,
    new.reasoning_tokens,
    new.unpriced_models
  from jsonb_array_elements(new.calls) with ordinality as e(c, ord)
  left join public.ai_model_pricing p on p.model = c->>'model';

  select coalesce(sum((c->>'cost')::numeric), 0)
  into new.cost_usd
  from jsonb_array_elements(new.calls) c;

  return new;
end;
$function$;
