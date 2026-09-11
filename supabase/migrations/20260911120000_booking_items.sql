-- venue_dishes.id has always been a generated uuid and the app already
-- treats it as that row's unique identifier (VenueDish.id, dish photo
-- lookups, venue_dish_categories' own FK target for comparison), but the
-- column itself was never actually declared a primary key -- just a uuid
-- column with a default. Backfilling it now (verified first: all 2973
-- existing rows already have distinct, non-null ids, so this is a no-op
-- for existing data) so booking_items.dish_id below has something to
-- reference.
alter table public.venue_dishes add primary key (id);

-- Lets a diner attach a food order to a seat booking: dishes picked from
-- the venue's own menu (venue_dishes), collected client-side in a cart
-- (see lib/features/booking/presentation/providers/cart_provider.dart)
-- and written here once the booking is created. dish_name/unit_price are
-- a snapshot of what was actually ordered at that price -- kept alongside
-- dish_id (a real link back to the live menu row) so a later menu edit,
-- repricing, or a dish being pulled from the menu entirely never rewrites
-- what this booking's order actually said at the time. venue_id is
-- denormalized straight off the parent booking (same shape as
-- bookings.venue_id sitting alongside bookings.seat_id) purely so the
-- owner-visibility policy below can use owns_venue() without a join.
create table public.booking_items (
  id uuid primary key default extensions.uuid_generate_v4(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  venue_id uuid not null references public.venues(id) on delete cascade,
  dish_id uuid references public.venue_dishes(id) on delete set null,
  dish_name text not null,
  unit_price numeric,
  quantity integer not null default 1 check (quantity > 0),
  created_at timestamptz not null default now()
);

create index booking_items_booking_id_idx on public.booking_items (booking_id);
create index booking_items_venue_id_idx on public.booking_items (venue_id);

alter table public.booking_items enable row level security;

-- A diner can manage the food order on any booking that's theirs --
-- mirrors "Customers can view/create/delete their own bookings" on
-- bookings itself. One permissive FOR ALL policy (rather than separate
-- INSERT/UPDATE/DELETE ones) since, unlike bookings, there's no
-- server-enforced lifecycle rule yet for editing an order after the
-- booking is confirmed -- the app only offers editing while the booking
-- is still pending (see seat_detail_sheet.dart's _YourBookingCard), this
-- is just the "for now" version of that until a real rule is needed here.
-- The with_check also pins venue_id to the booking's own venue_id, so a
-- row can't be inserted claiming a different venue than the booking it's
-- attached to.
create policy "Customers can manage their own booking's food order"
on public.booking_items
for all
using (exists (
  select 1 from public.bookings b
  where b.id = booking_id and b.user_id = auth.uid()
))
with check (exists (
  select 1 from public.bookings b
  where b.id = booking_id
    and b.user_id = auth.uid()
    and b.venue_id = venue_id
));

-- Kitchen-facing read access, matching "Owners can view their venue's
-- bookings" -- no write policy yet since nothing in the venue-owner side
-- (booki-partner) acts on food orders today.
create policy "Owners can view their venue's food orders"
on public.booking_items
for select
using (owns_venue(venue_id));

create policy "Admins can manage booking_items"
on public.booking_items
for all
using (is_admin())
with check (is_admin());
