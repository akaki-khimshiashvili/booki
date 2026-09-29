-- Lets an owner change an existing staff member's role directly (owner /
-- manager / staff) instead of having to remove and re-invite them.
-- Owner-only, same as remove_venue_staff, and self-role-change is
-- blocked for the same reason self-removal is: an owner could otherwise
-- accidentally demote themselves out of their own venue.
create or replace function public.update_venue_staff_role(
  p_venue_id uuid,
  p_target_user_id uuid,
  p_new_role text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_new_role not in ('owner', 'manager', 'staff') then
    raise exception 'invalid role';
  end if;

  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_target_user_id = auth.uid() then
    raise exception 'cannot change your own role';
  end if;

  update public.venue_staff
  set role = p_new_role
  where venue_id = p_venue_id and user_id = p_target_user_id;
end;
$$;

grant execute on function public.update_venue_staff_role(uuid, uuid, text) to authenticated;
