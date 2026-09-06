-- Follow-up to 20260906120000_enable_rls_remaining_tables.sql: four gaps
-- found during a full policy-by-policy audit of the schema. None of these
-- were reachable by an unauthenticated caller — all four are about a
-- legitimate, signed-in caller being able to do more than intended.

-- ---------------------------------------------------------------------------
-- 1) gaming_hub_details / venue_gaming_platforms: both are per-venue data
-- shaped exactly like venue_hours / venue_cuisines / venue_dish_categories,
-- but were missing the owner+admin manage policies every sibling table has
-- — leaving them writable by nobody but service_role. Mirrors the existing
-- pattern exactly.
-- ---------------------------------------------------------------------------
create policy "Admins can manage gaming_hub_details"
on public.gaming_hub_details
for all
using (is_admin())
with check (is_admin());

create policy "Owners can manage their venue's gaming hub details"
on public.gaming_hub_details
for all
using (owns_venue(venue_id))
with check (owns_venue(venue_id));

create policy "Admins can manage venue_gaming_platforms"
on public.venue_gaming_platforms
for all
using (is_admin())
with check (is_admin());

create policy "Owners can manage their venue's gaming platforms"
on public.venue_gaming_platforms
for all
using (owns_venue(venue_id))
with check (owns_venue(venue_id));

-- ---------------------------------------------------------------------------
-- 2) venues.rating_avg / rating_count / summary_embedding are derived
-- columns — maintained by update_venue_rating()/refresh_venue_rating()
-- (ratings trigger) and generate-venue-embedding (service role) respectively
-- — but "Owners can update their own venue" is row-scoped only, so a venue's
-- own staff could PATCH these directly (fake a rating, plant an arbitrary
-- embedding to game search ranking). Column-level REVOKE closes this
-- without touching the row-level policy or any other column: both
-- maintainer paths run as `postgres`/service_role, neither of which is
-- affected by revoking anon/authenticated.
-- ---------------------------------------------------------------------------
revoke update (rating_avg, rating_count, summary_embedding)
on public.venues
from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3) chat_messages: the app never inserts into this table directly (the
-- ai-chat edge function writes both sides of the conversation via its
-- service-role client) — so the existing insert policy was unused surface
-- that still let a caller hit the table directly and forge a role='assistant'
-- row (fabricated recommended_venue_ids / had_suggested_seat) in their own
-- conversation. Pins the policy to role='user', which is all it was ever
-- needed to allow.
-- ---------------------------------------------------------------------------
drop policy if exists "Users can insert messages in their own conversations" on public.chat_messages;

create policy "Users can insert messages in their own conversations"
on public.chat_messages
for insert
with check (
  role = 'user'
  and exists (
    select 1 from chat_conversations c
    where c.id = chat_messages.conversation_id
      and c.user_id = auth.uid()
  )
);

-- ---------------------------------------------------------------------------
-- 4) is_admin() / owns_venue(): every RLS policy in this schema calls one
-- of these two. Both already schema-qualify their table references
-- (public.profiles / public.venue_staff), so a hijacked search_path can't
-- redirect them today — but neither pins search_path, which is the
-- documented hardening for SECURITY DEFINER functions (and what Supabase's
-- own advisor flags). Re-created with a fixed search_path; bodies are
-- otherwise byte-for-byte the same, so no behavior change.
-- ---------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable security definer
set search_path = 'public'
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.owns_venue(venue_id uuid)
returns boolean
language sql
stable security definer
set search_path = 'public'
as $$
  select exists (
    select 1 from public.venue_staff
    where venue_staff.venue_id = owns_venue.venue_id
    and user_id = auth.uid()
  );
$$;
