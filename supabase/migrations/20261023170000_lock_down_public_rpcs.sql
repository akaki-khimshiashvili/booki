-- Two functions anyone could call through the API without signing in.
--
-- 1. queue_venue_embedding / process_pending_venue_embeddings: SECURITY
--    DEFINER and never revoked, so -- Postgres' default -- executable by
--    anon. Together they let anyone queue every venue and kick off the
--    sweep, each venue costing an OpenAI embedding call. Only the
--    embedding triggers (which run as the table owner) and the pg_cron
--    sweep (postgres) call them, so nothing in the app loses access.
--
-- 2. auth_providers_for_email: deliberately callable before sign-in (the
--    login, sign-up and password-reset screens use it to say "this email
--    uses Google"), but with no limit it answered "is this email
--    registered?" for as many addresses as anyone cared to try. It's now
--    throttled: per client IP, per email address, and overall. Over a
--    limit it quietly answers "nothing known" (an empty list), which the
--    app already treats as "no hint" -- sign-in itself is untouched, since
--    Supabase Auth does the actual credential checks.

revoke all on function public.queue_venue_embedding(uuid)
  from public, anon, authenticated;
revoke all on function public.process_pending_venue_embeddings()
  from public, anon, authenticated;

create table if not exists public.auth_lookup_rate_limits (
  bucket text primary key,
  window_start timestamptz not null default now(),
  request_count integer not null default 0
);

alter table public.auth_lookup_rate_limits enable row level security;
revoke all on table public.auth_lookup_rate_limits from public, anon, authenticated;

-- One fixed-window counter: true if this request still fits in
-- p_max per p_window for p_bucket (and counts it), false once it doesn't.
create or replace function public.auth_lookup_allowed(
  p_bucket text,
  p_max integer,
  p_window interval
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  insert into auth_lookup_rate_limits as r (bucket, window_start, request_count)
  values (p_bucket, now(), 1)
  on conflict (bucket) do update
    set window_start = case
          when r.window_start < now() - p_window then now()
          else r.window_start
        end,
        request_count = case
          when r.window_start < now() - p_window then 1
          else r.request_count + 1
        end
  returning request_count into v_count;
  return v_count <= p_max;
end;
$$;

revoke all on function public.auth_lookup_allowed(text, integer, interval)
  from public, anon, authenticated;

create or replace function public.auth_providers_for_email(p_email text)
returns text[]
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_headers jsonb := coalesce(
    nullif(current_setting('request.headers', true), '')::jsonb,
    '{}'::jsonb
  );
  v_ip text := coalesce(
    v_headers ->> 'cf-connecting-ip',
    v_headers ->> 'x-real-ip',
    btrim(split_part(v_headers ->> 'x-forwarded-for', ',', 1))
  );
  v_result text[];
begin
  if v_email = '' or length(v_email) > 320 then
    return '{}';
  end if;

  -- Limits: 10 lookups per IP and 5 per email address every 10 minutes,
  -- and 300 a minute in total (a backstop if the IP can't be told apart).
  -- Normal use is one or two lookups per sign-in attempt.
  if not public.auth_lookup_allowed('global', 300, interval '1 minute')
     or (v_ip is not null and v_ip <> ''
         and not public.auth_lookup_allowed('ip:' || v_ip, 10, interval '10 minutes'))
     or not public.auth_lookup_allowed(
          'email:' || md5(v_email), 5, interval '10 minutes') then
    return '{}';
  end if;

  with u as (
    select id, encrypted_password
    from auth.users
    where lower(email) = v_email
      and email_confirmed_at is not null
      and deleted_at is null
  )
  select coalesce(array_agg(distinct provider order by provider), '{}')
  into v_result
  from (
    select i.provider
    from auth.identities i
    join u on u.id = i.user_id
    union all
    select 'email' from u where coalesce(u.encrypted_password, '') <> ''
  ) providers;

  return v_result;
end;
$function$;

revoke all on function public.auth_providers_for_email(text) from public;
grant execute on function public.auth_providers_for_email(text) to anon, authenticated;

-- Old counters are useless after their window; clear them daily.
select cron.schedule(
  'purge-auth-lookup-rate-limits',
  '17 3 * * *',
  $$delete from public.auth_lookup_rate_limits where window_start < now() - interval '1 day'$$
);
