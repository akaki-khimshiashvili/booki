-- Owner is granted exclusively through the email-invite/accept flow --
-- update_venue_staff_role must not let it be handed out as a quick
-- dropdown reassignment (the UI no longer offers it either, but the RPC
-- needs to reject it too, since it's callable directly).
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
  if p_new_role not in ('manager', 'staff') then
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
