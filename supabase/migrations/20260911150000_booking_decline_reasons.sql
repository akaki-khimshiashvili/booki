-- Lets venue staff say *why* a booking request was declined, instead of a
-- diner just seeing "declined" with no explanation -- and lets a diner
-- browsing seats see that another diner already has a pending request in
-- for one, so they don't waste a request on a seat/time that's about to be
-- taken out from under them.

-- ---------------------------------------------------------------------------
-- booking_items.unavailable: staff toggle ("we don't have this dish right
-- now") on a still-pending request's food order, checked before declining
-- so the decline can say which dish(es) were the actual problem. Defaults
-- false; never auto-set by anything, purely a staff action.
-- ---------------------------------------------------------------------------
alter table public.booking_items
  add column unavailable boolean not null default false;

-- Owners already have a read-only policy on booking_items ("Owners can
-- view their venue's food orders"); this adds the matching write path for
-- just this one flag, kept separate from that SELECT policy and from the
-- customer's own FOR ALL policy so staff still can't insert/delete a
-- diner's order lines, only flag one as unavailable.
create policy "Owners can flag their venue's food order availability"
on public.booking_items
for update
using (owns_venue(venue_id))
with check (owns_venue(venue_id));

-- ---------------------------------------------------------------------------
-- bookings.decline_reason / decline_note: set together with status =
-- 'cancelled' by whatever declined the request --
-- 'food_unavailable' (staff had flagged unavailable dishes and declined;
--   decline_note is those dishes' names, comma-joined) --
-- 'seat_conflict' (a different pending request on the same seat/overlapping
--   time got accepted first -- set automatically, not by a staff choice;
--   decline_note is null) --
-- 'other' or null (a plain decline with no specific reason given).
-- Structured rather than pre-rendered text so each client (the diner app,
-- any future one) can localize/word the message itself.
-- ---------------------------------------------------------------------------
alter table public.bookings
  add column decline_reason text,
  add column decline_note text;

alter table public.bookings
  add constraint bookings_decline_reason_check
  check (decline_reason is null or decline_reason in ('food_unavailable', 'seat_conflict', 'other'));

-- ---------------------------------------------------------------------------
-- get_pending_seat_windows: the minimal, privacy-preserving slice of other
-- diners' in-flight requests a seat-browsing diner needs -- which seat,
-- and the time window it'd occupy if accepted -- with no name, party size,
-- or anything else identifying who requested it. bookings itself has no
-- public-read policy (RLS scopes it to the requester and venue staff
-- only, on purpose), so this is a narrow SECURITY DEFINER escape hatch
-- for that one fact, same pattern as owns_venue()/is_admin() below it.
-- ---------------------------------------------------------------------------
create or replace function public.get_pending_seat_windows(p_venue_id uuid)
returns table (seat_id uuid, start_time timestamptz, end_time timestamptz)
language sql
stable
security definer
set search_path to 'public'
as $$
  select seat_id, start_time, end_time
  from public.bookings
  where venue_id = p_venue_id
    and status = 'pending'
    and end_time >= now();
$$;
