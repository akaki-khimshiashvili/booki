-- booking_items: the database decides what an order line says, not the app.
--
-- The diner app inserts order lines itself (BookingRepository.
-- saveBookingItems), and until now the row was stored exactly as sent --
-- dish_name and unit_price included. Anyone calling the API directly with
-- their own session could order a real dish at 0.01 GEL, invent a dish, or
-- point at another venue's dish; the venue would see that order and the
-- Booki stats would count it.
--
-- For requests from the app (anon/authenticated) this trigger now:
--   INSERT  requires a dish_id from the booking's own venue and overwrites
--           dish_name / unit_price with the menu's current values (the
--           snapshot the booking_items migration intended), forces
--           quantity into 1..50 and the unavailable flag to false, and only
--           allows it while the booking is still pending or confirmed.
--   UPDATE  only the `unavailable` flag may change, and only by the venue
--           (owns_venue). This also narrows "Owners can flag their venue's
--           food order availability", which as a plain UPDATE policy let
--           owners rewrite any column of a diner's order.
--   DELETE  only while the booking is still pending or confirmed (the
--           edit-order flow deletes and reinserts), so a finished visit's
--           order -- and the stats built on it -- stays as it was.
-- Admins, service_role, SECURITY DEFINER functions and FK cascades (e.g.
-- deleting a booking, or a dish being removed from the menu) are not
-- affected.

create or replace function public.guard_booking_item()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_booking_status text;
  v_booking_venue uuid;
  v_dish_name text;
  v_dish_price numeric;
  v_dish_venue uuid;
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return coalesce(new, old);
  end if;

  if tg_op = 'DELETE' then
    select b.status into v_booking_status
      from bookings b where b.id = old.booking_id;
    -- No booking row: it's being deleted itself, so this is its cascade.
    if found and v_booking_status not in ('pending', 'confirmed') then
      raise exception 'booking_items_locked: this booking''s food order can no longer be changed';
    end if;
    return old;
  end if;

  if tg_op = 'UPDATE' then
    if (new.id, new.booking_id, new.venue_id, new.dish_id, new.dish_name,
        new.unit_price, new.quantity, new.created_at)
       is distinct from
       (old.id, old.booking_id, old.venue_id, old.dish_id, old.dish_name,
        old.unit_price, old.quantity, old.created_at) then
      raise exception 'booking_items_readonly: an order line can''t be edited, only flagged unavailable by the venue';
    end if;
    if new.unavailable is distinct from old.unavailable
       and not owns_venue(new.venue_id) then
      raise exception 'booking_items_readonly: only the venue can flag a dish unavailable';
    end if;
    return new;
  end if;

  -- INSERT
  select b.status, b.venue_id into v_booking_status, v_booking_venue
    from bookings b where b.id = new.booking_id;
  if not found or v_booking_status not in ('pending', 'confirmed') then
    raise exception 'booking_items_locked: this booking''s food order can no longer be changed';
  end if;

  if new.dish_id is null then
    raise exception 'booking_items_invalid_dish: pick a dish from the venue''s menu';
  end if;
  select d.name, d.price, d.venue_id into v_dish_name, v_dish_price, v_dish_venue
    from venue_dishes d where d.id = new.dish_id;
  if not found or v_dish_venue is distinct from v_booking_venue then
    raise exception 'booking_items_invalid_dish: that dish isn''t on this venue''s menu';
  end if;

  if new.quantity is null or new.quantity < 1 or new.quantity > 50 then
    raise exception 'booking_items_invalid_quantity: quantity must be between 1 and 50';
  end if;

  new.venue_id := v_booking_venue;
  new.dish_name := v_dish_name;
  new.unit_price := v_dish_price;
  new.unavailable := false;
  return new;
end;
$$;

drop trigger if exists trg_guard_booking_item on public.booking_items;
create trigger trg_guard_booking_item
  before insert or update or delete on public.booking_items
  for each row execute function public.guard_booking_item();
