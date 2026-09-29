-- Follow-up to 20260921140000 / 20260921150000.
--
-- 1. Three venue-config tables the role migration missed still used
--    owns_venue() (any role) for writes, so a plain "staff" account could
--    change a venue's extra categories and gaming-hub setup. Same owner +
--    manager rule as the other configuration tables. Public SELECT policies
--    and the admin policies are untouched.
-- 2. The admin panel shows how many diners saved each venue as a favourite;
--    favorites only had a per-user SELECT policy, so admins get one too.

drop policy if exists "Owners can manage their venue's categories" on public.venue_categories;
create policy "Owners and managers can manage their venue's categories"
  on public.venue_categories for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's gaming hub details" on public.gaming_hub_details;
create policy "Owners and managers can manage their venue's gaming hub details"
  on public.gaming_hub_details for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's gaming platforms" on public.venue_gaming_platforms;
create policy "Owners and managers can manage their venue's gaming platforms"
  on public.venue_gaming_platforms for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

create policy "Admins can view favorites"
  on public.favorites for select
  using (public.is_admin());
