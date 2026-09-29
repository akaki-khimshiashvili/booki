-- "Are you still coming?" -- an hour before a confirmed booking, the Booki
-- app reminds the diner (a notification scheduled on their phone) and
-- asks them to either confirm they're on their way or cancel. This stores
-- the answer:
--   coming     -> bookings.guest_confirmed_at = now(); booki-partner shows
--                 the venue a "Confirmed arrival" mark on that booking.
--   not coming -> the booking is cancelled (decline_reason
--                 'guest_cancelled') and, if nothing else still holds the
--                 seat, the seat is released so someone else can book it.
--
-- Diners have no UPDATE policy on bookings (only venues do), so this goes
-- through a SECURITY DEFINER function that checks ownership itself rather
-- than opening a general update policy.

alter table public.bookings
  add column if not exists guest_confirmed_at timestamptz;

create or replace function public.respond_to_booking_reminder(
  p_booking_id uuid,
  p_coming boolean
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_booking public.bookings%rowtype;
begin
  select * into v_booking
  from public.bookings
  where id = p_booking_id and user_id = auth.uid()
  for update;

  if not found then
    raise exception 'booking not found' using errcode = 'P0002';
  end if;

  if v_booking.status <> 'confirmed' then
    raise exception 'this booking is no longer active' using errcode = '22023';
  end if;

  if p_coming then
    update public.bookings
    set guest_confirmed_at = now()
    where id = p_booking_id;
    return;
  end if;

  update public.bookings
  set status = 'cancelled',
      decline_reason = 'guest_cancelled',
      decline_note = null
  where id = p_booking_id;

  -- Same rule as staff releasing one booking in booki-partner: the seat
  -- only goes back to available once nothing else is still booked on it.
  update public.seats s
  set status = 'available',
      status_updated_at = now(),
      status_updated_by = null
  where s.id = v_booking.seat_id
    and s.status = 'reserved'
    and not exists (
      select 1 from public.bookings b
      where b.seat_id = s.id
        and b.id <> p_booking_id
        and b.status in ('pending', 'confirmed')
        and b.end_time >= now()
    );
end;
$$;

revoke execute on function public.respond_to_booking_reminder(uuid, boolean) from public, anon;
grant execute on function public.respond_to_booking_reminder(uuid, boolean) to authenticated;
