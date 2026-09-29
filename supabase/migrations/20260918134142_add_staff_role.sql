-- Adds a third assignable role, "staff", alongside the existing "owner"
-- and "manager". venue_staff itself has no CHECK constraint on role (any
-- text is already accepted there), so only venue_staff_invites -- which
-- gates what an owner can invite someone as -- needs widening.
alter table public.venue_staff_invites
  drop constraint venue_staff_invites_role_check;

alter table public.venue_staff_invites
  add constraint venue_staff_invites_role_check
  check (role = any (array['owner', 'manager', 'staff']));
