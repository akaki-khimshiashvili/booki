-- get_venue_staff and get_venue_staff_invites have been silently failing
-- since they were first added: their RETURNS TABLE output columns
-- (user_id / role) shadow the plain "user_id" / "role" identifiers used,
-- unqualified, in each function's own authorization check. PL/pgSQL's
-- default variable_conflict='error' behavior then raises "column
-- reference is ambiguous" on every call -- every caller (including the
-- owner's own dashboard) got a 400 back, which get-my-venue.ts silently
-- swallowed into an empty array. Qualifying every column reference with
-- its table alias removes the ambiguity.
create or replace function public.get_venue_staff(p_venue_id uuid)
returns table (
  user_id uuid,
  role text,
  full_name text,
  email text,
  phone text,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid()
  ) then
    raise exception 'not authorized for this venue';
  end if;

  return query
    select vs.user_id, vs.role, p.full_name, u.email::text, p.phone, vs.created_at
    from public.venue_staff vs
    left join public.profiles p on p.id = vs.user_id
    left join auth.users u on u.id = vs.user_id
    where vs.venue_id = p_venue_id
    order by vs.role, vs.created_at;
end;
$$;

grant execute on function public.get_venue_staff(uuid) to authenticated;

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
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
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
