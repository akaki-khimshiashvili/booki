-- Rate-limits how fast a single diner can fire off booking requests, so a
-- buggy client or someone deliberately hammering "Request this seat"
-- can't spam the bookings table (and, downstream, staff's pending-request
-- inbox / OS notifications) into uselessness.
--
-- Rule: at most 5 booking requests per rolling 2-minute window; the one
-- that tips it over 5 also starts a 5-minute cooldown, during which every
-- further attempt is rejected outright (not just throttled back to the
-- 2-minute window) until the cooldown itself expires, at which point the
-- count starts fresh.
--
-- Enforced in the database (a BEFORE INSERT trigger on `bookings`), not
-- just client-side in booki -- the app's own createBooking already skips
-- straight to a table insert under RLS, so a purely client-side limit
-- would be trivial to bypass by calling the API directly. Manual/staff
-- bookings (mark_seat_booked_manually, see the unify_manual_bookings
-- migration) always insert with user_id null and are deliberately exempt
-- -- staff aren't the abuse case this guards against, and are already
-- trusted with their own unrestricted turnover rule.

create table if not exists public.booking_rate_limits (
  user_id uuid primary key references auth.users (id) on delete cascade,
  window_start timestamptz not null default now(),
  request_count integer not null default 0,
  blocked_until timestamptz
);

-- RLS enabled with no policies at all: nobody gets direct read/write
-- access to this table under their own role, the same "escape hatch only"
-- shape as booking_activity_log. Only the SECURITY DEFINER trigger below
-- ever touches it.
alter table public.booking_rate_limits enable row level security;

create or replace function public.enforce_booking_rate_limit()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  max_requests constant integer := 5;
  request_window constant interval := interval '2 minutes';
  cooldown constant interval := interval '5 minutes';
  rl public.booking_rate_limits;
  remaining_minutes integer;
begin
  -- Manual/staff bookings (mark_seat_booked_manually) always insert with
  -- user_id null -- see this file's own doc comment above.
  if new.user_id is null then
    return new;
  end if;

  select * into rl
    from public.booking_rate_limits
    where user_id = new.user_id
    for update;

  if rl is null then
    insert into public.booking_rate_limits (user_id, window_start, request_count)
    values (new.user_id, now(), 1);
    return new;
  end if;

  if rl.blocked_until is not null and now() < rl.blocked_until then
    remaining_minutes := ceil(extract(epoch from (rl.blocked_until - now())) / 60)::integer;
    raise exception 'Too many booking requests. Please try again in % minute(s).', remaining_minutes
      using errcode = 'P0001';
  end if;

  -- Cooldown (if any) has expired, or the rolling window itself has --
  -- either way this request starts a fresh count of 1.
  if rl.blocked_until is not null or now() - rl.window_start > request_window then
    update public.booking_rate_limits
      set window_start = now(), request_count = 1, blocked_until = null
      where user_id = new.user_id;
    return new;
  end if;

  if rl.request_count + 1 > max_requests then
    update public.booking_rate_limits
      set blocked_until = now() + cooldown
      where user_id = new.user_id;
    raise exception 'Too many booking requests. Please wait 5 minutes before trying again.'
      using errcode = 'P0001';
  end if;

  update public.booking_rate_limits
    set request_count = rl.request_count + 1
    where user_id = new.user_id;
  return new;
end;
$$;

drop trigger if exists trg_enforce_booking_rate_limit on public.bookings;
create trigger trg_enforce_booking_rate_limit
  before insert on public.bookings
  for each row execute function public.enforce_booking_rate_limit();
