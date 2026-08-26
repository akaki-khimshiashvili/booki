-- Lets each venue group its menu into categories it defines itself (e.g.
-- "Starters", "Mains", "Drinks") for display, instead of one flat dish
-- list. Categories are per-venue (owners create their own, not a shared
-- global list like cuisines/gaming_platforms). venue_dishes.category_id
-- is optional (ON DELETE SET NULL) so existing dishes, and any dish added
-- without picking a category, keep working — the apps show those under
-- an "Uncategorized" bucket rather than requiring a category up front.

create table public.venue_dish_categories (
  id uuid primary key default uuid_generate_v4(),
  venue_id uuid not null references public.venues(id) on delete cascade,
  name text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create index venue_dish_categories_venue_id_idx
  on public.venue_dish_categories (venue_id);

alter table public.venue_dishes
  add column category_id uuid references public.venue_dish_categories(id) on delete set null;

alter table public.venue_dish_categories enable row level security;

-- Mirrors the existing venue_dishes policies exactly (see
-- "Anyone/Owners/Admins ... venue_dishes") so categories are readable by
-- anyone, writable by the venue's own staff (owns_venue) or platform
-- admins (is_admin).
create policy "Anyone can view venue_dish_categories"
  on public.venue_dish_categories
  for select
  using (true);

create policy "Owners can manage their venue's dish categories"
  on public.venue_dish_categories
  for all
  using (owns_venue(venue_id))
  with check (owns_venue(venue_id));

create policy "Admins can manage venue_dish_categories"
  on public.venue_dish_categories
  for all
  using (is_admin())
  with check (is_admin());
