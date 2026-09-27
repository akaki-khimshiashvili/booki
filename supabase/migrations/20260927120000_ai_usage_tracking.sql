-- AI assistant cost tracking: one ai_usage row per assistant reply the
-- ai-chat function produces, holding every billed OpenAI call made while
-- answering that one diner message (translation, tool round, reply round,
-- embeddings, title, script repair...). The admin dashboard reads it to show
-- spend and cost per message.
--
-- Prices live in ai_model_pricing (USD per 1M tokens) rather than in the
-- function, so a price change is a row update, not a redeploy. cost_usd is
-- computed once on insert and frozen, so later price edits never rewrite
-- what past messages actually cost.

create table if not exists public.ai_model_pricing (
  model text primary key,
  input_per_1m numeric not null,
  cached_input_per_1m numeric not null,
  output_per_1m numeric not null,
  updated_at timestamptz not null default now()
);

insert into public.ai_model_pricing (model, input_per_1m, cached_input_per_1m, output_per_1m)
values
  ('gpt-6-luna', 0.10, 0.01, 0.50),
  ('gpt-4o-mini', 0.15, 0.075, 0.60),
  ('text-embedding-3-small', 0.02, 0.02, 0)
on conflict (model) do nothing;

create table if not exists public.ai_usage (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  user_id uuid references auth.users (id) on delete set null,
  conversation_id uuid references public.chat_conversations (id) on delete set null,
  message_id uuid references public.chat_messages (id) on delete set null,
  -- [{step, model, prompt, cached, completion, reasoning}, ...] as logged by
  -- the function. prompt includes cached; completion includes reasoning.
  calls jsonb not null default '[]'::jsonb,
  prompt_tokens integer not null default 0,
  cached_tokens integer not null default 0,
  completion_tokens integer not null default 0,
  reasoning_tokens integer not null default 0,
  cost_usd numeric(14, 8) not null default 0,
  -- Models in `calls` with no ai_model_pricing row (counted as $0).
  unpriced_models text[] not null default '{}'
);

create index if not exists ai_usage_created_at_idx on public.ai_usage (created_at);

create or replace function public.ai_usage_compute_cost()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  select
    coalesce(sum((c->>'prompt')::integer), 0),
    coalesce(sum((c->>'cached')::integer), 0),
    coalesce(sum((c->>'completion')::integer), 0),
    coalesce(sum((c->>'reasoning')::integer), 0),
    coalesce(sum(
      (greatest((c->>'prompt')::numeric - (c->>'cached')::numeric, 0) * p.input_per_1m
        + (c->>'cached')::numeric * p.cached_input_per_1m
        + (c->>'completion')::numeric * p.output_per_1m) / 1000000
    ), 0),
    coalesce(array_agg(distinct c->>'model') filter (where p.model is null), '{}')
  into
    new.prompt_tokens,
    new.cached_tokens,
    new.completion_tokens,
    new.reasoning_tokens,
    new.cost_usd,
    new.unpriced_models
  from jsonb_array_elements(new.calls) c
  left join public.ai_model_pricing p on p.model = c->>'model';
  return new;
end;
$function$;

drop trigger if exists ai_usage_compute_cost on public.ai_usage;
create trigger ai_usage_compute_cost
  before insert on public.ai_usage
  for each row execute function public.ai_usage_compute_cost();

-- Written by the ai-chat function with the service role; read by admins.
alter table public.ai_usage enable row level security;
alter table public.ai_model_pricing enable row level security;

drop policy if exists "Admins read ai usage" on public.ai_usage;
create policy "Admins read ai usage" on public.ai_usage
  for select to authenticated using (public.is_admin());

drop policy if exists "Admins manage ai pricing" on public.ai_model_pricing;
create policy "Admins manage ai pricing" on public.ai_model_pricing
  for all to authenticated using (public.is_admin()) with check (public.is_admin());
