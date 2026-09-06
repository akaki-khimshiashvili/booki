-- Closes the last gap from a full public-schema RLS audit: five tables had
-- row level security disabled while anon/authenticated held full
-- INSERT/SELECT/UPDATE/DELETE grants on them (the project's standard
-- baseline — see e.g. venues/bookings/profiles, which are only safe because
-- RLS policies narrow what those grants can actually touch). Without a
-- policy, disabled RLS meant every row was reachable by anyone holding the
-- public anon key, no session required.
--
-- Worst of the five: venue_staff had no protection at all, and owns_venue()
-- (used everywhere else in this schema to gate venue-management access)
-- reads directly from venue_staff. Anyone could have inserted themselves as
-- staff of any venue and inherited full management rights over it.
--
-- spatial_ref_sys (PostGIS system table, owned by the postgis extension) is
-- deliberately NOT included: this project's role can't ALTER a table it
-- doesn't own ("must be owner of table spatial_ref_sys"), which matches
-- Supabase's own documented guidance that this table is a standing
-- false-positive in their RLS linter. Its unnecessary anon/authenticated
-- write grants (INSERT/UPDATE/DELETE/TRUNCATE — it's read-only reference
-- data that PostGIS functions consult, never written by the app) were
-- already revoked directly against the linked project, matching the intent
-- of this migration without needing ownership.

-- ---------------------------------------------------------------------------
-- venue_staff: defines who manages which venue (owns_venue() reads this
-- table). Membership changes stay admin-only until a real self-service
-- invite-acceptance flow exists (venue_staff_invites is already
-- admin-only-managed, with no accept path yet) — so no authenticated-user
-- insert/update/delete policy is added here on purpose. Staff can see their
-- venue's own roster, matching the owns_venue() convention used for every
-- other venue-child table (dishes, hours, seating areas, media, ...).
-- ---------------------------------------------------------------------------
alter table public.venue_staff enable row level security;

create policy "Admins can manage venue_staff"
on public.venue_staff
for all
using (is_admin())
with check (is_admin());

create policy "Staff can view their venue's roster"
on public.venue_staff
for select
using (owns_venue(venue_id));

-- ---------------------------------------------------------------------------
-- venue_categories: public tag data, same shape as venue_cuisines /
-- venue_dish_categories / venue_audience_tags — mirrors their exact policy
-- set for consistency.
-- ---------------------------------------------------------------------------
alter table public.venue_categories enable row level security;

create policy "Anyone can view venue_categories"
on public.venue_categories
for select
using (true);

create policy "Admins can manage venue_categories"
on public.venue_categories
for all
using (is_admin())
with check (is_admin());

create policy "Owners can manage their venue's categories"
on public.venue_categories
for all
using (owns_venue(venue_id))
with check (owns_venue(venue_id));

-- ---------------------------------------------------------------------------
-- documents / document_chunks: compiled source text + embeddings that feed
-- the AI chat (see generate-venue-embedding). Never written by client code
-- today — only the edge function's service-role client writes them, which
-- bypasses RLS regardless — so no client-facing insert/update/delete policy
-- is added. Venue owners can read their own venue's compiled documents
-- (useful to see what the AI was actually given); document_chunks is a raw
-- internal artifact with no evidenced UI need, so it's admin-only.
-- ---------------------------------------------------------------------------
alter table public.documents enable row level security;

create policy "Admins can manage documents"
on public.documents
for all
using (is_admin())
with check (is_admin());

create policy "Owners can view their venue's documents"
on public.documents
for select
using (owns_venue(venue_id));

alter table public.document_chunks enable row level security;

create policy "Admins can manage document_chunks"
on public.document_chunks
for all
using (is_admin())
with check (is_admin());
