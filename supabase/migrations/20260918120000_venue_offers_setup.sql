-- venue_offers was created directly in the Supabase dashboard (no tracked
-- migration exists for it) with RLS already enabled and two staff-facing
-- policies in place ("Staff can view their venue's offers" via
-- owns_venue(), "Owners and managers can manage their venue's offers" via
-- venue_staff role) — but no policy lets an ordinary diner read offers at
-- all. That's the actual gap blocking the new Offers tab: offers are
-- public marketing content (same shape as venues/cuisines/
-- venue_categories), so this adds the one missing public SELECT policy
-- without touching the staff policies that already exist.
drop policy if exists "Anyone can view venue_offers" on public.venue_offers;
create policy "Anyone can view venue_offers"
on public.venue_offers
for select
using (true);

-- ---------------------------------------------------------------------------
-- get_offers: the Offers tab's list RPC. Joins each offer to its venue for
-- display (title, district, price tier, rating, cover photo, coordinates —
-- the last two so the client can sort/filter by distance the same way
-- venue_location_section.dart already does, via DistanceService, without
-- introducing a second PostGIS query pattern into this schema). Title/
-- description pick the caller's language from the offer's own bilingual
-- columns (no translations-table indirection needed — venue_offers already
-- stores title_en/title_ka directly), falling back to whichever language
-- is populated if the other is null. Excludes offers whose venue is
-- inactive or that have already fully ended; still-running and
-- not-yet-started offers both show, same as venues showing before "now".
-- CREATE OR REPLACE FUNCTION cannot add columns to a function's RETURNS
-- TABLE (see 20260823120000_venue_detail_closing_time.sql for the same
-- constraint hit on get_venue_detail), so the old signature is dropped
-- first.
drop function if exists public.get_offers(text);

create function public.get_offers(lang text default 'en'::text)
returns table (
  id uuid,
  venue_id uuid,
  venue_title text,
  venue_district_name text,
  venue_price_tier text,
  venue_primary_category text,
  venue_rating_avg numeric,
  venue_rating_count integer,
  venue_cover_image_path text,
  latitude double precision,
  longitude double precision,
  title text,
  description_html text,
  photo_path text,
  start_date date,
  start_time time,
  end_date date,
  end_time time,
  created_at timestamptz
)
language sql
stable
as $function$
  select
    o.id,
    o.venue_id,
    coalesce(t_venue_title.translated_text, v.title) as venue_title,
    coalesce(t_district.translated_text, r.name) as venue_district_name,
    v.price_tier::text as venue_price_tier,
    v.primary_category::text as venue_primary_category,
    v.rating_avg as venue_rating_avg,
    v.rating_count as venue_rating_count,
    (
      select m.storage_path
      from public.media m
      where m.venue_id = v.id and m.is_cover
      order by m.sort_order
      limit 1
    ) as venue_cover_image_path,
    ST_Y(v.location::geometry) as latitude,
    ST_X(v.location::geometry) as longitude,
    case lang
      when 'ka' then coalesce(o.title_ka, o.title_en)
      else coalesce(o.title_en, o.title_ka)
    end as title,
    case lang
      when 'ka' then coalesce(o.description_ka_html, o.description_en_html)
      else coalesce(o.description_en_html, o.description_ka_html)
    end as description_html,
    o.photo_path,
    o.start_date,
    o.start_time,
    o.end_date,
    o.end_time,
    o.created_at
  from public.venue_offers o
  join public.venues v on v.id = o.venue_id
  left join public.regions r on r.id = v.district_id
  left join public.translations t_venue_title
    on t_venue_title.entity_type = 'venue'
    and t_venue_title.entity_id = v.id
    and t_venue_title.field_name = 'title'
    and t_venue_title.language_code = lang::language_code
  left join public.translations t_district
    on t_district.entity_type = 'region'
    and t_district.entity_id = r.id
    and t_district.field_name = 'name'
    and t_district.language_code = lang::language_code
  where v.is_active = true
    and o.end_date >= current_date
  order by o.created_at desc;
$function$;

grant execute on function public.get_offers(text) to anon, authenticated;
