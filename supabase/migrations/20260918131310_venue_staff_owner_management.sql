-- Lets a venue owner manage their own venue's staff roster from the
-- partner dashboard, without needing a platform admin. venue_staff and
-- venue_staff_invites currently only allow writes via is_admin() ("Admins
-- can manage venue_staff[_invites]"), and profiles can't be read
-- cross-user by an owner at all -- so listing/removing staff needs
-- SECURITY DEFINER functions that check owner status themselves rather
-- than relying on RLS (which we leave untouched).

-- Full staff roster for a venue. SECURITY DEFINER is required here since
-- "Users can view their own profile" otherwise blocks an owner from
-- reading a co-worker's profile row.
create or replace function public.get_venue_staff(p_venue_id uuid)
returns table (
  user_id uuid,
  role text,
  full_name text,
  phone text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = auth.uid()
  ) then
    raise exception 'not authorized for this venue';
  end if;

  return query
    select vs.user_id, vs.role, p.full_name, p.phone, vs.created_at
    from public.venue_staff vs
    left join public.profiles p on p.id = vs.user_id
    where vs.venue_id = p_venue_id
    order by vs.role, vs.created_at;
end;
$$;

grant execute on function public.get_venue_staff(uuid) to authenticated;

-- Pending invites for a venue -- owner-only, since it surfaces emails
-- that haven't accepted yet.
create or replace function public.get_venue_staff_invites(p_venue_id uuid)
returns table (
  id uuid,
  email text,
  role text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = auth.uid() and role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  return query
    select vsi.id, vsi.email, vsi.role, vsi.created_at
    from public.venue_staff_invites vsi
    where vsi.venue_id = p_venue_id and vsi.status = 'pending'
    order by vsi.created_at desc;
end;
$$;

grant execute on function public.get_venue_staff_invites(uuid) to authenticated;

-- Owner-only removal -- deletes the venue_staff row outright (not a
-- soft-disable), so the removed person's next login attempt is rejected
-- the same way login/actions.ts already rejects anyone with zero
-- venue_staff rows. Self-removal is blocked so an owner can't
-- accidentally lock themselves out of their own venue.
create or replace function public.remove_venue_staff(
  p_venue_id uuid,
  p_target_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = auth.uid() and role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_target_user_id = auth.uid() then
    raise exception 'cannot remove yourself';
  end if;

  delete from public.venue_staff
  where venue_id = p_venue_id and user_id = p_target_user_id;
end;
$$;

grant execute on function public.remove_venue_staff(uuid, uuid) to authenticated;

-- Owner-only cancellation of a pending invite (sent to the wrong email,
-- or the owner changed their mind before it was accepted). Marks it
-- revoked rather than deleting, matching the status column's existing
-- pending/accepted/revoked lifecycle.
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
    select 1 from public.venue_staff
    where venue_id = v_venue_id and user_id = auth.uid() and role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  update public.venue_staff_invites
  set status = 'revoked'
  where id = p_invite_id;
end;
$$;

grant execute on function public.cancel_venue_staff_invite(uuid) to authenticated;
