-- profiles.full_name is frequently null (nothing requires staff to fill
-- it in), which made get_venue_staff's roster unreadable -- every unnamed
-- row just said "Unnamed staff" with no way to tell which person it was.
-- Join in auth.users.email too: this is safe here specifically because
-- the function is SECURITY DEFINER, owned by postgres (which has SELECT
-- on auth.users), and access is still gated the same way as before --
-- only a venue's own staff can call it, and only for that one venue.
-- The return row shape changed (added email), so the old signature has
-- to be dropped before it can be recreated.
drop function if exists public.get_venue_staff(uuid);

create function public.get_venue_staff(p_venue_id uuid)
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
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = auth.uid()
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
