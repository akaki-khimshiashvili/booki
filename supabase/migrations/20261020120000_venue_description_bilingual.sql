-- Venues now carry their description in both English and Georgian.
--
-- `description` stays the English text (rather than being renamed to
-- description_en) because the Booki app, booki-admin and the embedding
-- pipeline all read it already; `description_ka` sits next to it. Both
-- are capped at 500 characters -- the longest existing description is 73,
-- so no row is affected. Filling in both is enforced by the partner
-- dashboard rather than NOT NULL, since 85 existing venues have none yet
-- and other writers (admin) shouldn't start failing.

alter table public.venues add column if not exists description_ka text;

alter table public.venues
  add constraint venues_description_length
    check (char_length(description) <= 500),
  add constraint venues_description_ka_length
    check (char_length(description_ka) <= 500);

comment on column public.venues.description is
  'English description shown to diners (max 500 chars). Georgian is description_ka.';

comment on column public.venues.description_ka is
  'Georgian description shown to diners (max 500 chars). English is description.';

-- create_owner_venue gains p_description_ka. It's the last parameter and
-- defaults to null, so any caller still using the old argument list keeps
-- working. Dropped first: adding a parameter with CREATE OR REPLACE would
-- leave the old signature behind as a second overload.
drop function if exists public.create_owner_venue(
  text, text, venue_category, uuid, price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[]
);

create function public.create_owner_venue(
  p_title text,
  p_description text,
  p_primary_category venue_category,
  p_district_id uuid,
  p_price_tier price_tier,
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
  p_cuisine_ids uuid[],
  p_description_ka text default null
)
returns uuid
language plpgsql
security definer
set search_path to 'public'
as $function$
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
  if char_length(trim(coalesce(p_description, ''))) > 500
     or char_length(trim(coalesce(p_description_ka, ''))) > 500 then
    raise exception 'Description can be at most 500 characters';
  end if;

  insert into public.venues (
    owner_id, title, description, description_ka, original_language,
    primary_category, district_id, price_tier, address_line, location,
    avg_cost_per_customer_min, avg_cost_per_customer_max,
    whatsapp, website_url, instagram_url, facebook_url, telegram_url,
    is_active
  ) values (
    v_uid,
    trim(p_title),
    nullif(trim(coalesce(p_description, '')), ''),
    nullif(trim(coalesce(p_description_ka, '')), ''),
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
$function$;

revoke all on function public.create_owner_venue(
  text, text, venue_category, uuid, price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[], text
) from public, anon;

grant execute on function public.create_owner_venue(
  text, text, venue_category, uuid, price_tier, text,
  double precision, double precision, numeric, numeric,
  text, text, text, text, text, uuid[], text
) to authenticated, service_role;

-- PostgREST caches function signatures; pick up the new one right away.
notify pgrst, 'reload schema';
