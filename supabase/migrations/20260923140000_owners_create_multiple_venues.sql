-- Owners can create as many venues as they like, not one per invite.
--
-- Who may create a venue:
--   * anyone who already owns a venue, or
--   * an invited owner with an open venue-creation invite (their first).
-- Creating a venue still uses up an open invite if there is one, so the
-- admin's "invited, no venue yet" list clears once they've started.
--
-- Replaces get_my_venue_creation_invite / create_venue_from_invite from
-- 20260923120000; nothing deployed calls those yet.

drop function if exists public.get_my_venue_creation_invite();
drop function if exists public.create_venue_from_invite(
  text, text, public.venue_category, uuid, public.price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
);

-- The caller's open venue-creation invite, if any.
create or replace function public.my_open_venue_invite_id()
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

revoke all on function public.my_open_venue_invite_id() from public, anon;

create or replace function public.can_create_venue()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid() is not null and (
    exists (
      select 1 from public.venue_staff vs
      where vs.user_id = auth.uid() and vs.role = 'owner'
    )
    or public.my_open_venue_invite_id() is not null
  );
$$;

revoke all on function public.can_create_venue() from public, anon;
grant execute on function public.can_create_venue() to authenticated;

-- Creates a venue owned by the caller. Owners have no INSERT policy on
-- venues (only admins do), so this is the one sanctioned path. The venue
-- starts inactive: hidden from the consumer app until an admin reviews it
-- and switches it on in booki-admin.
create or replace function public.create_owner_venue(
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

  v_invite_id := public.my_open_venue_invite_id();

  if v_invite_id is null and not exists (
    select 1 from public.venue_staff vs
    where vs.user_id = v_uid and vs.role = 'owner'
  ) then
    raise exception 'Only venue owners can create a venue'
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

  if v_invite_id is not null then
    update public.venue_staff_invites
    set venue_id = v_venue_id,
        status = 'accepted',
        accepted_at = coalesce(accepted_at, now())
    where id = v_invite_id;
  end if;

  return v_venue_id;
end;
$$;

revoke all on function public.create_owner_venue(
  text, text, public.venue_category, uuid, public.price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
) from public, anon;
grant execute on function public.create_owner_venue(
  text, text, public.venue_category, uuid, public.price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
) to authenticated;
