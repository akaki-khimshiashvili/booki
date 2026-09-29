-- venues SELECT was only "is_active = true" (plus admins), so a venue's
-- own owner/managers/staff lost sight of it -- and with it the ability to
-- UPDATE it, since updates only reach visible rows -- whenever it was
-- inactive. Owner-created venues start inactive until an admin reviews
-- them (create_venue_from_invite), so the owner must still see and edit
-- theirs in the meantime.
create policy "Staff can view their own venues"
  on public.venues
  for select
  using (public.owns_venue(id));
