-- Enforce the venue roles in the database, not just by hiding tabs.
--
-- Until now most write policies used owns_venue(), which is true for ANY
-- row in venue_staff -- so a plain "staff" account could edit hours,
-- photos, dishes, venue info and the seat layout by calling the API
-- directly. The intended split:
--
--   owner    everything (plus Booki stats/insights/reviews and staff
--            management, which were already owner-only).
--   manager  venue configuration (info, hours, photos, dishes, seating,
--            offers, closed dates) and the live work below. Not stats,
--            not staff management.
--   staff    the live work only: seat status, manual bookings, answering
--            booking requests (bookings / booking_items updates stay on
--            owns_venue(), so that keeps working), reading the activity log.
--
-- Reads are unchanged (the diner app still sees everything it did).
-- Owners keep the database rights to the live work too; the app just
-- doesn't surface it for them.

-- 1. Role check used by the policies below. SECURITY DEFINER so a policy
-- on venue_staff itself can call it without recursing into its own RLS.
create or replace function public.has_venue_role(p_venue_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = any (p_roles)
  );
$$;

grant execute on function public.has_venue_role(uuid, text[]) to authenticated;

-- 2. Venue configuration: owner + manager only. (Each table keeps its
-- existing admin policy and public SELECT policy.)
drop policy if exists "Owners can update their own venue" on public.venues;
create policy "Owners and managers can update their venue"
  on public.venues for update
  using (public.has_venue_role(id, array['owner', 'manager']))
  with check (public.has_venue_role(id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's hours" on public.venue_hours;
create policy "Owners and managers can manage their venue's hours"
  on public.venue_hours for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's media" on public.media;
create policy "Owners and managers can manage their venue's media"
  on public.media for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's dishes" on public.venue_dishes;
create policy "Owners and managers can manage their venue's dishes"
  on public.venue_dishes for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's dish categories" on public.venue_dish_categories;
create policy "Owners and managers can manage their venue's dish categories"
  on public.venue_dish_categories for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's audience tags" on public.venue_audience_tags;
create policy "Owners and managers can manage their venue's audience tags"
  on public.venue_audience_tags for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's cuisines" on public.venue_cuisines;
create policy "Owners and managers can manage their venue's cuisines"
  on public.venue_cuisines for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Owners can manage their venue's seating areas" on public.venue_seating_areas;
create policy "Owners and managers can manage their venue's seating areas"
  on public.venue_seating_areas for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Venue staff can insert pending changes" on public.venue_pending_changes;
create policy "Owners and managers can insert pending changes"
  on public.venue_pending_changes for insert
  with check (
    public.has_venue_role(venue_id, array['owner', 'manager'])
    and submitted_by = auth.uid()
  );

-- 3. Seats. Adding/removing a seat is configuration (owner + manager).
-- Updating one is split: everyone at the venue may change the live state,
-- but only owner/manager may change what the seat *is* (see the trigger).
drop policy if exists "Owners can manage their venue's seats" on public.seats;

create policy "Owners and managers can add seats"
  on public.seats for insert
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

create policy "Owners and managers can remove seats"
  on public.seats for delete
  using (public.has_venue_role(venue_id, array['owner', 'manager']));

create policy "Venue staff can update their venue's seats"
  on public.seats for update
  using (public.owns_venue(venue_id))
  with check (public.owns_venue(venue_id));

-- RLS can't limit an UPDATE to certain columns, so a trigger does: a plain
-- "staff" account may only change the live-state columns. Comparing the
-- whole row minus those columns means any column added to seats later is
-- protected by default. auth.uid() is null for the service role / SQL
-- editor, which stay unrestricted; the manual-booking RPCs are SECURITY
-- DEFINER but still see the caller's auth.uid(), and only touch live columns.
create or replace function public.restrict_staff_seat_updates()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_live text[] := array[
    'status', 'status_updated_at', 'status_updated_by',
    'manual_guest_name', 'manual_guest_phone', 'manual_booked_for'
  ];
begin
  if auth.uid() is null
     or public.is_admin()
     or public.has_venue_role(old.venue_id, array['owner', 'manager']) then
    return new;
  end if;

  if (to_jsonb(new) - v_live) is distinct from (to_jsonb(old) - v_live) then
    raise exception 'staff can only change a seat''s live status, not its setup'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_restrict_staff_seat_updates on public.seats;
create trigger trg_restrict_staff_seat_updates
  before update on public.seats
  for each row execute function public.restrict_staff_seat_updates();

-- 4. Roster: staff management is owner-only, so a manager/staff account
-- can see its own membership row (the app needs that to work out the
-- role) but not the rest of the team. The owner-only RPCs are unaffected.
drop policy if exists "Staff can view their venue's roster" on public.venue_staff;
create policy "Members see their own row, owners see the roster"
  on public.venue_staff for select
  using (
    user_id = auth.uid()
    or public.has_venue_role(venue_id, array['owner'])
  );
