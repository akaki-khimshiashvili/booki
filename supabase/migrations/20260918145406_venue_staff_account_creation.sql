-- Manager/staff accounts are now created directly by the venue owner
-- (username + password), instead of going through an email invite --
-- only "owner" invitations still use email. Since Supabase Auth has no
-- native username sign-in, a created account's real auth.users.email is
-- a synthetic address (see the edge function), and `username` here is
-- what staff actually type in to log in. It's unique (case-insensitively)
-- and constrained to a safe character set since it becomes part of that
-- synthetic email's local-part.
alter table public.profiles add column if not exists username text;
alter table public.profiles add column if not exists address text;

alter table public.profiles
  add constraint profiles_username_format
  check (username is null or username ~ '^[a-zA-Z0-9_]{3,32}$');

create unique index if not exists profiles_username_unique_idx
  on public.profiles (lower(username))
  where username is not null;

-- get_venue_staff now also surfaces username, so the roster can display
-- it for accounts created this way (owner rows, still email-invited,
-- keep falling back to email in the UI). Return shape changed, so the
-- old signature has to be dropped before it can be recreated.
drop function if exists public.get_venue_staff(uuid);

create function public.get_venue_staff(p_venue_id uuid)
returns table (
  user_id uuid,
  role text,
  full_name text,
  username text,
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
    select vs.user_id, vs.role, p.full_name, p.username, u.email::text, p.phone, vs.created_at
    from public.venue_staff vs
    left join public.profiles p on p.id = vs.user_id
    left join auth.users u on u.id = vs.user_id
    where vs.venue_id = p_venue_id
    order by vs.role, vs.created_at;
end;
$$;

grant execute on function public.get_venue_staff(uuid) to authenticated;
