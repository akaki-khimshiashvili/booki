-- Booking rules the database now enforces itself, instead of trusting the
-- diner app to have checked them (BookingRepository.createBooking runs the
-- same checks client-side, but a direct API call skips the app entirely).
--
-- 1. enforce_booking_rules (new): for a diner's own booking request --
--    - it's for themselves, as a 'pending' request: status, staff response
--      and guest fields are reset, so nobody can confirm their own booking;
--    - the seat belongs to the venue, party size is 1..50, and the start
--      is between "now" (with a little slack) and 30 days ahead;
--    - no double booking: the same rule as isBookingSlotAvailable in
--      lib/core/utils/booking_window.dart -- not inside another pending or
--      confirmed booking on that seat, and at least 2 hours before the
--      next one -- checked under a per-seat lock, so two requests racing
--      for the same table can't both get in;
--    - end_time is computed here (bookingEndTime: 2h30m, cut short by the
--      next booking), not taken from the request;
--    - at most 5 active (pending or confirmed, not yet over) bookings per
--      account at a time.
--    Staff adding a walk-in (user_id null, guest_name set) must actually be
--    staff at that venue. Admins and server-side code are not affected.
--
-- 2. enforce_booking_rate_limit (fixed): the 5-minute cooldown never
--    happened. It was written in the same transaction as the RAISE that
--    rejected the request, so the rollback erased it. Now the request that
--    uses up the window's last slot starts the cooldown itself, and that
--    request succeeds, so the cooldown is actually saved.

-- ---------------------------------------------------------------------------
-- Seat availability, seen across every diner's bookings (RLS only shows a
-- diner their own). Returns the end_time a booking starting at p_start may
-- have, or raises slot_taken. Locks the seat for the rest of the
-- transaction so concurrent requests are checked one after another.
-- ---------------------------------------------------------------------------
create or replace function public.booking_slot_end_time(
  p_seat_id uuid,
  p_start timestamptz
)
returns timestamptz
language plpgsql
security definer
set search_path = public
as $$
declare
  v_next_start timestamptz;
begin
  perform pg_advisory_xact_lock(hashtextextended('booking_seat:' || p_seat_id::text, 0));

  if exists (
    select 1 from bookings b
    where b.seat_id = p_seat_id
      and b.status in ('pending', 'confirmed')
      and b.end_time >= now()
      and b.start_time <= p_start
      and b.end_time > p_start
  ) then
    raise exception 'slot_taken: that seat is already booked around this time';
  end if;

  select min(b.start_time) into v_next_start
  from bookings b
  where b.seat_id = p_seat_id
    and b.status in ('pending', 'confirmed')
    and b.end_time >= now()
    and b.start_time > p_start;

  if v_next_start is not null and p_start + interval '2 hours' > v_next_start then
    raise exception 'slot_taken: that seat is booked too soon after this time';
  end if;

  return least(
    p_start + interval '2 hours 30 minutes',
    coalesce(v_next_start, 'infinity'::timestamptz)
  );
end;
$$;

revoke all on function public.booking_slot_end_time(uuid, timestamptz)
  from public, anon;
grant execute on function public.booking_slot_end_time(uuid, timestamptz)
  to authenticated, service_role;

-- SECURITY INVOKER on purpose: current_user tells an app request
-- (authenticated) apart from server-side code, and the checks it does
-- itself only need what the caller can already see (their own bookings,
-- their own venue_staff row, seats).
create or replace function public.enforce_booking_rules()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  max_active constant integer := 5;
  v_active integer;
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  -- A walk-in added by venue staff: no diner account behind it.
  if new.user_id is null then
    if not exists (
      select 1 from venue_staff vs
      where vs.venue_id = new.venue_id and vs.user_id = auth.uid()
    ) then
      raise exception 'not authorized for this venue';
    end if;
    return new;
  end if;

  if new.user_id is distinct from auth.uid() then
    raise exception 'bookings can only be made for your own account';
  end if;

  -- Only ever a request; the venue confirms or declines it.
  new.status := 'pending';
  new.responded_at := null;
  new.responded_by := null;
  new.decline_reason := null;
  new.decline_note := null;
  new.guest_name := null;
  new.guest_phone := null;
  new.guest_confirmed_at := null;
  new.feedback_prompted_at := null;

  if not exists (
    select 1 from seats s where s.id = new.seat_id and s.venue_id = new.venue_id
  ) then
    raise exception 'seat not found at this venue';
  end if;

  if new.party_size is null or new.party_size < 1 or new.party_size > 50 then
    raise exception 'invalid party size';
  end if;

  if new.start_time is null
     or new.start_time < now() - interval '15 minutes'
     or new.start_time > now() + interval '30 days' then
    raise exception 'invalid booking time';
  end if;

  select count(*) into v_active
  from bookings b
  where b.user_id = new.user_id
    and b.status in ('pending', 'confirmed')
    and b.end_time >= now();
  if v_active >= max_active then
    raise exception 'booking_limit_reached: you already have % active bookings', max_active;
  end if;

  new.end_time := booking_slot_end_time(new.seat_id, new.start_time);
  return new;
end;
$$;

drop trigger if exists trg_enforce_booking_rules on public.bookings;
create trigger trg_enforce_booking_rules
  before insert on public.bookings
  for each row execute function public.enforce_booking_rules();

-- ---------------------------------------------------------------------------
-- Rate limit, fixed. Same limits: 5 requests per 2 minutes, then 5 minutes
-- of cooldown. Only requests that go through count (a rejected one rolls
-- back with everything else in its transaction).
-- ---------------------------------------------------------------------------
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
  if new.user_id is null then
    return new;
  end if;

  insert into public.booking_rate_limits (user_id, window_start, request_count)
  values (new.user_id, now(), 0)
  on conflict (user_id) do nothing;

  select * into rl
    from public.booking_rate_limits
    where user_id = new.user_id
    for update;

  if rl.blocked_until is not null and now() < rl.blocked_until then
    remaining_minutes := ceil(extract(epoch from (rl.blocked_until - now())) / 60)::integer;
    raise exception 'Too many booking requests. Please try again in % minute(s).', remaining_minutes
      using errcode = 'P0001';
  end if;

  if rl.blocked_until is not null or now() - rl.window_start > request_window then
    rl.window_start := now();
    rl.request_count := 0;
    rl.blocked_until := null;
  end if;

  rl.request_count := rl.request_count + 1;
  -- This request uses the window's last slot: it goes through, and the
  -- cooldown starts now, saved along with it.
  if rl.request_count >= max_requests then
    rl.blocked_until := now() + cooldown;
  end if;

  update public.booking_rate_limits
    set window_start = rl.window_start,
        request_count = rl.request_count,
        blocked_until = rl.blocked_until
    where user_id = new.user_id;
  return new;
end;
$$;
