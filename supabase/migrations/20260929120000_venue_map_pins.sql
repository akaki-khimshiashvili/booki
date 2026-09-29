-- Everything the app's venue map needs to drop one pin per venue and show
-- its little popup (name, rating, cover photo) — and nothing else, so the
-- map can load every active venue in one light call instead of paging
-- through get_venues, which doesn't expose coordinates at all.
--
-- Same active-venue rule (is_active) and cover-photo rule (media.is_cover,
-- first by sort_order) as the rest of the app's read paths. Venues without
-- a location are skipped: there's nowhere to put their pin.
create or replace function public.get_venue_map_pins(lang text default 'en'::text)
returns table(
  id uuid,
  title text,
  primary_category text,
  rating_avg numeric,
  rating_count integer,
  cover_image_path text,
  latitude double precision,
  longitude double precision
)
language sql
stable
as $function$
  select
    v.id,
    coalesce(t_title.translated_text, v.title) as title,
    v.primary_category::text,
    v.rating_avg,
    v.rating_count,
    (
      select m.storage_path
      from public.media m
      where m.venue_id = v.id and m.is_cover
      order by m.sort_order
      limit 1
    ) as cover_image_path,
    ST_Y(v.location::geometry) as latitude,
    ST_X(v.location::geometry) as longitude
  from public.venues v
  left join public.translations t_title
    on t_title.entity_type = 'venue'
    and t_title.entity_id = v.id
    and t_title.field_name = 'title'
    and t_title.language_code = lang::language_code
  where v.is_active
    and v.location is not null;
$function$;

grant execute on function public.get_venue_map_pins(text) to anon, authenticated;
