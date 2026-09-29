-- Admins now invite a venue owner by email alone, with no venue attached;
-- the invited owner then creates the venue themselves from booki-partner.
--
-- A "venue-creation invite" is a venue_staff_invites row with venue_id
-- null (only ever role = 'owner'). It stays open -- status 'pending'
-- until the invitee sets a password, then 'accepted' -- until the owner
-- creates their venue, at which point venue_id is filled in and the
-- invite is used up. One invite = one venue; inviting the same email
-- again (after that) lets them create another.

alter table public.venue_staff_invites
  alter column venue_id drop not null;

alter table public.venue_staff_invites
  add constraint venue_staff_invites_venueless_owner_only
  check (venue_id is not null or role = 'owner');

-- At most one open venue-creation invite per email, so the claim below
-- is never ambiguous.
create unique index if not exists venue_staff_invites_open_venue_creation_idx
  on public.venue_staff_invites (lower(email))
  where venue_id is null and status in ('pending', 'accepted');

-- The caller's open venue-creation invite, if any (matched on their auth
-- email). booki-partner uses this to decide whether to offer "Create
-- venue" instead of the no-access screen.
create or replace function public.get_my_venue_creation_invite()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select vsi.id
  from public.venue_staff_invites vsi
  where vsi.venue_id is null
    and vsi.role = 'owner'
    and vsi.status in ('pending', 'accepted')
    and lower(vsi.email) = (
      select lower(u.email) from auth.users u where u.id = auth.uid()
    )
  order by vsi.created_at
  limit 1;
$$;

revoke all on function public.get_my_venue_creation_invite() from public, anon;
grant execute on function public.get_my_venue_creation_invite() to authenticated;

-- Creates a venue owned by the caller, using up their open
-- venue-creation invite. Owners have no INSERT policy on venues (only
-- admins do), so this is the one sanctioned path. The venue starts
-- inactive: it's hidden from the consumer app until an admin reviews it
-- and switches it on in booki-admin.
create or replace function public.create_venue_from_invite(
  p_title text,
  p_description text,
  p_primary_category public.venue_category,
  p_district_id uuid,
  p_price_tier public.price_tier,
  p_address_line text,
  p_latitude double precision,
  p_longitude double precision,
  p_avg_cost_min numeric,
  p_avg_cost_max numeric,
  p_whatsapp text,
  p_website_url text,
  p_instagram_url text,
  p_facebook_url text,
  p_telegram_url text,
  p_cuisine_ids uuid[]
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_invite_id uuid;
  v_venue_id uuid;
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  select vsi.id into v_invite_id
  from public.venue_staff_invites vsi
  where vsi.venue_id is null
    and vsi.role = 'owner'
    and vsi.status in ('pending', 'accepted')
    and lower(vsi.email) = (
      select lower(u.email) from auth.users u where u.id = v_uid
    )
  order by vsi.created_at
  limit 1
  for update;

  if v_invite_id is null then
    raise exception 'This account has no open invitation to create a venue'
      using errcode = '42501';
  end if;

  if length(trim(coalesce(p_title, ''))) < 2 then
    raise exception 'Venue name is required';
  end if;
  if p_district_id is null then
    raise exception 'District is required';
  end if;
  if p_latitude is null or p_longitude is null
     or p_latitude not between -90 and 90
     or p_longitude not between -180 and 180 then
    raise exception 'A valid location is required';
  end if;
  if p_avg_cost_min is null or p_avg_cost_max is null
     or p_avg_cost_min < 0 or p_avg_cost_max < p_avg_cost_min then
    raise exception 'Average cost range is invalid';
  end if;

  insert into public.venues (
    owner_id, title, description, original_language, primary_category,
    district_id, price_tier, address_line, location,
    avg_cost_per_customer_min, avg_cost_per_customer_max,
    whatsapp, website_url, instagram_url, facebook_url, telegram_url,
    is_active
  ) values (
    v_uid,
    trim(p_title),
    nullif(trim(coalesce(p_description, '')), ''),
    'ka',
    p_primary_category,
    p_district_id,
    p_price_tier,
    nullif(trim(coalesce(p_address_line, '')), ''),
    st_setsrid(st_makepoint(p_longitude, p_latitude), 4326)::geography,
    p_avg_cost_min,
    p_avg_cost_max,
    nullif(trim(coalesce(p_whatsapp, '')), ''),
    nullif(trim(coalesce(p_website_url, '')), ''),
    nullif(trim(coalesce(p_instagram_url, '')), ''),
    nullif(trim(coalesce(p_facebook_url, '')), ''),
    nullif(trim(coalesce(p_telegram_url, '')), ''),
    false
  )
  returning id into v_venue_id;

  insert into public.venue_staff (venue_id, user_id, role)
  values (v_venue_id, v_uid, 'owner');

  if p_cuisine_ids is not null and cardinality(p_cuisine_ids) > 0 then
    insert into public.venue_cuisines (venue_id, cuisine_id)
    select v_venue_id, c.id
    from public.cuisines c
    where c.id = any (p_cuisine_ids);
  end if;

  update public.venue_staff_invites
  set venue_id = v_venue_id,
      status = 'accepted',
      accepted_at = coalesce(accepted_at, now())
  where id = v_invite_id;

  return v_venue_id;
end;
$$;

revoke all on function public.create_venue_from_invite(
  text, text, public.venue_category, uuid, public.price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
) from public, anon;
grant execute on function public.create_venue_from_invite(
  text, text, public.venue_category, uuid, public.price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
) to authenticated;
