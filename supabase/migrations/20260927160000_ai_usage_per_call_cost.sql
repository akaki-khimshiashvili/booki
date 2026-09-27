-- Per-model cost breakdown for the admin AI Metrics page: the ai_usage
-- trigger now also writes each call's own cost into its `calls` entry
-- ({step, model, prompt, cached, completion, reasoning, cost}), priced and
-- frozen at insert time exactly like the row's total cost_usd — so the
-- breakdown by model always adds up to the total, even after a price change.

create or replace function public.ai_usage_compute_cost()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  select
    coalesce(jsonb_agg(
      c || jsonb_build_object('cost', coalesce(
        (greatest((c->>'prompt')::numeric - (c->>'cached')::numeric, 0) * p.input_per_1m
          + (c->>'cached')::numeric * p.cached_input_per_1m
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

-- Rows written before this migration: add each call's cost, scaled so the
-- calls still sum to the row's frozen cost_usd.
update public.ai_usage u
set calls = (
  select jsonb_agg(
    e.c || jsonb_build_object('cost',
      case when x.raw_total > 0 then e.raw * u.cost_usd / x.raw_total else 0 end)
    order by e.ord)
  from (
    select c, ord, coalesce(
      (greatest((c->>'prompt')::numeric - (c->>'cached')::numeric, 0) * p.input_per_1m
        + (c->>'cached')::numeric * p.cached_input_per_1m
        + (c->>'completion')::numeric * p.output_per_1m) / 1000000, 0) as raw
    from jsonb_array_elements(u.calls) with ordinality as a(c, ord)
    left join public.ai_model_pricing p on p.model = c->>'model'
  ) e
  cross join lateral (
    select sum(coalesce(
      (greatest((c2->>'prompt')::numeric - (c2->>'cached')::numeric, 0) * p2.input_per_1m
        + (c2->>'cached')::numeric * p2.cached_input_per_1m
        + (c2->>'completion')::numeric * p2.output_per_1m) / 1000000, 0)) as raw_total
    from jsonb_array_elements(u.calls) c2
    left join public.ai_model_pricing p2 on p2.model = c2->>'model'
  ) x
)
where jsonb_array_length(u.calls) > 0
  and not (u.calls -> 0 ? 'cost');
