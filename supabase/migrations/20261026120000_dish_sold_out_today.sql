-- Dishes a venue has run out of for the day.
--
-- booki-partner's Menu tab lets anyone working at the venue (owner,
-- manager or staff) mark a dish "unavailable today". It's stored as the
-- Georgian date it was marked on, not as a flag that someone has to clear:
-- a dish counts as sold out only while sold_out_on is today in
-- Asia/Tbilisi, so every dish is back on the menu at midnight on its own,
-- with no cron job. Booking is same-day only (booking_window.dart), so
-- "today" is always the day the food is being ordered for.
--
-- One row per dish at most: marking it again just moves the date, and
-- "available again" deletes the row.
--
-- Who can write: any venue role (owns_venue), unlike venue_dishes itself,
-- which only owners/managers can edit. Running out of a dish is live,
-- front-of-house work, same as seat status. Reads are public, like the
-- menu, so the diner app can grey the dish out.
--
-- Enforcement: guard_booking_item (below) refuses an order line for a dish
-- that's sold out today, so a diner whose menu was a few seconds stale, or
-- who calls the API directly, still can't order it. That check runs in the
-- same transaction as the insert, so it can't be raced.

create table public.venue_dish_sold_out (
  dish_id uuid primary key references public.venue_dishes(id) on delete cascade,
  venue_id uuid not null references public.venues(id) on delete cascade,
  sold_out_on date not null default (now() at time zone 'Asia/Tbilisi')::date,
  marked_by uuid default auth.uid() references auth.users(id) on delete set null,
  marked_at timestamptz not null default now()
);

create index venue_dish_sold_out_venue_id_idx
  on public.venue_dish_sold_out (venue_id);

-- The database fills in which venue the dish belongs to and today's date,
-- so a caller can't mark another venue's dish (the policy below checks the
-- venue this sets) or a day other than today.
create or replace function public.prepare_dish_sold_out()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_dish_venue uuid;
begin
  select d.venue_id into v_dish_venue
    from venue_dishes d where d.id = new.dish_id;
  if not found then
    raise exception 'dish_not_found: that dish isn''t on the menu';
  end if;

  new.venue_id := v_dish_venue;
  if current_user in ('anon', 'authenticated') and not is_admin() then
    new.sold_out_on := (now() at time zone 'Asia/Tbilisi')::date;
    new.marked_by := auth.uid();
    new.marked_at := now();
  end if;
  return new;
end;
$$;

create trigger trg_prepare_dish_sold_out
  before insert or update on public.venue_dish_sold_out
  for each row execute function public.prepare_dish_sold_out();

alter table public.venue_dish_sold_out enable row level security;

create policy "Anyone can view venue_dish_sold_out"
  on public.venue_dish_sold_out for select
  using (true);

create policy "Venue staff can mark dishes sold out"
  on public.venue_dish_sold_out for insert
  with check (public.owns_venue(venue_id));

create policy "Venue staff can update sold-out dishes"
  on public.venue_dish_sold_out for update
  using (public.owns_venue(venue_id))
  with check (public.owns_venue(venue_id));

create policy "Venue staff can mark dishes available"
  on public.venue_dish_sold_out for delete
  using (public.owns_venue(venue_id));

create policy "Admins can manage venue_dish_sold_out"
  on public.venue_dish_sold_out for all
  using (is_admin())
  with check (is_admin());

grant select on public.venue_dish_sold_out to anon, authenticated;
grant insert, update, delete on public.venue_dish_sold_out to authenticated;

-- Whether [p_dish_id] is sold out today (Asia/Tbilisi).
create or replace function public.dish_sold_out_today(p_dish_id uuid)
returns boolean
language sql
stable
set search_path = public
as $$
  select exists (
    select 1 from venue_dish_sold_out s
    where s.dish_id = p_dish_id
      and s.sold_out_on = (now() at time zone 'Asia/Tbilisi')::date
  );
$$;

-- Both apps subscribe to this table so a dish greys out (and comes back)
-- live, without a reload.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'venue_dish_sold_out'
  ) then
    alter publication supabase_realtime add table public.venue_dish_sold_out;
  end if;
end $$;


-- guard_booking_item: same as 20261025120000_security_audit_fixes.sql, plus
-- the sold-out check on INSERT. The dish_unavailable prefix is what the
-- diner app matches on to tell the diner which dish ran out.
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
    if found and v_booking_status <> 'pending' then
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
  if not found or v_booking_status <> 'pending' then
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

  if dish_sold_out_today(new.dish_id) then
    raise exception 'dish_unavailable: % is no longer available today', v_dish_name;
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
