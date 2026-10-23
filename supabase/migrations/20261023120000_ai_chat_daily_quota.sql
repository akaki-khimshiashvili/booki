-- Daily Booki AI message quota.
--
-- Every diner gets AI_CHAT_DAILY_LIMIT (10) chat messages per Georgian
-- calendar day, counted across all of their conversations and reset at
-- midnight Asia/Tbilisi. Messages sent from the app's booking form (the
-- "Book" form on a suggested venue) don't count toward it; they have their
-- own, larger, hidden cap (booking_form_count) purely so a modified client
-- can't dress every message up as a booking-form one to chat for free.
--
-- Security model: the ai-chat edge function (service_role) is the only
-- thing that can change a count, through consume_/refund_ai_chat_quota.
-- Diners can read their own row (get_my_ai_chat_quota, or a plain select)
-- and nothing else: no insert/update/delete grant, no write policy. A new
-- conversation, a reinstall or a cleared cache all see the same row, since
-- it's keyed by user and day on the server.

create table if not exists public.ai_chat_daily_usage (
  user_id uuid not null references auth.users (id) on delete cascade,
  usage_date date not null,
  message_count integer not null default 0 check (message_count >= 0),
  booking_form_count integer not null default 0 check (booking_form_count >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, usage_date)
);

alter table public.ai_chat_daily_usage enable row level security;

revoke all on table public.ai_chat_daily_usage from public, anon, authenticated;
grant select on table public.ai_chat_daily_usage to authenticated;
grant all on table public.ai_chat_daily_usage to service_role;

drop policy if exists "Diners read their own AI chat usage" on public.ai_chat_daily_usage;
create policy "Diners read their own AI chat usage"
on public.ai_chat_daily_usage
for select
to authenticated
using (user_id = auth.uid());

-- The limits and the "day" live in one place, so the edge function, the app
-- and the reset time can never disagree.
create or replace function public.ai_chat_daily_limit()
returns integer
language sql
immutable
as $$ select 10 $$;

create or replace function public.ai_chat_booking_form_daily_limit()
returns integer
language sql
immutable
as $$ select 20 $$;

create or replace function public.ai_chat_usage_day()
returns date
language sql
stable
as $$ select (now() at time zone 'Asia/Tbilisi')::date $$;

create or replace function public.ai_chat_quota_resets_at(p_day date)
returns timestamptz
language sql
stable
as $$ select ((p_day + 1)::timestamp at time zone 'Asia/Tbilisi') $$;

-- Takes one message from today's quota, atomically: the conditional UPDATE
-- holds the row lock, so concurrent requests can never push the count past
-- the limit. allowed = false (and nothing changed) once the limit is hit.
create or replace function public.consume_ai_chat_quota(
  p_user_id uuid,
  p_booking_form boolean
)
returns table (
  allowed boolean,
  used integer,
  daily_limit integer,
  usage_date date,
  resets_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
#variable_conflict use_column
declare
  v_day date := ai_chat_usage_day();
  v_row ai_chat_daily_usage;
begin
  if p_user_id is null then
    raise exception 'consume_ai_chat_quota: user id required';
  end if;

  insert into ai_chat_daily_usage (user_id, usage_date)
  values (p_user_id, v_day)
  on conflict on constraint ai_chat_daily_usage_pkey do nothing;

  if p_booking_form then
    update ai_chat_daily_usage u
      set booking_form_count = u.booking_form_count + 1, updated_at = now()
      where u.user_id = p_user_id
        and u.usage_date = v_day
        and u.booking_form_count < ai_chat_booking_form_daily_limit()
      returning * into v_row;
  else
    update ai_chat_daily_usage u
      set message_count = u.message_count + 1, updated_at = now()
      where u.user_id = p_user_id
        and u.usage_date = v_day
        and u.message_count < ai_chat_daily_limit()
      returning * into v_row;
  end if;

  allowed := v_row.user_id is not null;
  if not allowed then
    select * into v_row
      from ai_chat_daily_usage u
      where u.user_id = p_user_id and u.usage_date = v_day;
  end if;

  used := v_row.message_count;
  daily_limit := ai_chat_daily_limit();
  usage_date := v_day;
  resets_at := ai_chat_quota_resets_at(v_day);
  return next;
end;
$$;

-- Gives a message back when the request that consumed it failed before a
-- reply was produced, so an error never costs the diner part of their day.
-- Refunds the day the message was taken from, even across midnight.
create or replace function public.refund_ai_chat_quota(
  p_user_id uuid,
  p_booking_form boolean,
  p_usage_date date
)
returns void
language sql
security definer
set search_path = public
as $$
  update ai_chat_daily_usage u
    set message_count = case
          when p_booking_form then u.message_count
          else greatest(u.message_count - 1, 0)
        end,
        booking_form_count = case
          when p_booking_form then greatest(u.booking_form_count - 1, 0)
          else u.booking_form_count
        end,
        updated_at = now()
    where u.user_id = p_user_id and u.usage_date = p_usage_date;
$$;

revoke all on function public.consume_ai_chat_quota(uuid, boolean)
  from public, anon, authenticated;
revoke all on function public.refund_ai_chat_quota(uuid, boolean, date)
  from public, anon, authenticated;
grant execute on function public.consume_ai_chat_quota(uuid, boolean) to service_role;
grant execute on function public.refund_ai_chat_quota(uuid, boolean, date) to service_role;

-- What the app shows ("3/10"): the caller's own count for today. Takes no
-- user id, so it can only ever answer for auth.uid().
create or replace function public.get_my_ai_chat_quota()
returns table (
  used integer,
  daily_limit integer,
  resets_at timestamptz
)
language sql
stable
security definer
set search_path = public
as $$
  select
    coalesce((
      select u.message_count
      from ai_chat_daily_usage u
      where u.user_id = auth.uid() and u.usage_date = ai_chat_usage_day()
    ), 0),
    ai_chat_daily_limit(),
    ai_chat_quota_resets_at(ai_chat_usage_day())
  where auth.uid() is not null;
$$;

revoke all on function public.get_my_ai_chat_quota() from public, anon;
grant execute on function public.get_my_ai_chat_quota() to authenticated;
