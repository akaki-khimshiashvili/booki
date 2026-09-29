-- cancel_venue_staff_invite previously soft-cancelled by flipping status
-- to 'revoked', keeping the row around. The owner wants a cancelled
-- invite actually gone from the database, not just hidden from the
-- Pending Invites list (which already only reads status='pending' rows) --
-- so this switches it to a hard delete.
create or replace function public.cancel_venue_staff_invite(p_invite_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_venue_id uuid;
begin
  select venue_id into v_venue_id
    from public.venue_staff_invites
    where id = p_invite_id and status = 'pending';

  if v_venue_id is null then
    raise exception 'invite not found';
  end if;

  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = v_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  delete from public.venue_staff_invites where id = p_invite_id;
end;
$$;

grant execute on function public.cancel_venue_staff_invite(uuid) to authenticated;
