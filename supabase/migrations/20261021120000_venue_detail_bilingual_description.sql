-- Partners now write the venue description in both languages directly on
-- the venue: `description` is English and `description_ka` is Georgian.
-- get_venue_detail picks the column matching the caller's language. If
-- that one is blank it falls back to the old translations row, and then to
-- the other language, so a venue that has filled in only one language
-- still shows a description instead of nothing.
--
-- Same signature and return columns as before, so CREATE OR REPLACE is
-- enough. Only the description expression and the group by change.
create or replace function public.get_venue_detail(p_venue_id uuid, lang text default 'en'::text)
returns table(
  id uuid,
  title text,
  description text,
  primary_category text,
  address_line text,
  district_name text,
  whatsapp text,
  website_url text,
  instagram_url text,
  facebook_url text,
  telegram_url text,
  rating_avg numeric,
  rating_count integer,
  latitude double precision,
  longitude double precision,
  cuisines text[],
  is_open boolean,
  next_open_day smallint,
  next_open_time time without time zone,
  today_open_time time without time zone,
  today_close_time time without time zone,
  today_is_closed boolean
)
language sql
stable
as $function$
  select
    v.id,
    coalesce(t_title.translated_text, v.title) as title,
    case lang
      when 'ka' then coalesce(
        nullif(trim(v.description_ka), ''),
        nullif(trim(t_desc.translated_text), ''),
        nullif(trim(v.description), '')
      )
      else coalesce(
        nullif(trim(v.description), ''),
        nullif(trim(t_desc.translated_text), ''),
        nullif(trim(v.description_ka), '')
      )
    end as description,
    v.primary_category::text,
    v.address_line,
    coalesce(t_district.translated_text, r.name) as district_name,
    v.whatsapp,
    v.website_url,
    v.instagram_url,
    v.facebook_url,
    v.telegram_url,
    v.rating_avg,
    v.rating_count,
    ST_Y(v.location::geometry) as latitude,
    ST_X(v.location::geometry) as longitude,
    coalesce(
      array_agg(distinct c.name) filter (where c.name is not null),
      '{}'
    ) as cuisines,
    status.is_open,
    status.next_open_day,
    status.next_open_time,
    status.today_open_time,
    status.today_close_time,
    status.today_is_closed
  from venues v
  left join translations t_title
    on t_title.entity_type = 'venue' and t_title.entity_id = v.id
    and t_title.field_name = 'title' and t_title.language_code = lang::language_code
  left join translations t_desc
    on t_desc.entity_type = 'venue' and t_desc.entity_id = v.id
    and t_desc.field_name = 'description' and t_desc.language_code = lang::language_code
  left join regions r on r.id = v.district_id
  left join translations t_district
    on t_district.entity_type = 'region' and t_district.entity_id = r.id
    and t_district.field_name = 'name' and t_district.language_code = lang::language_code
  left join venue_cuisines vc on vc.venue_id = v.id
  left join cuisines c on c.id = vc.cuisine_id
  left join lateral get_venue_open_status(v.id) status on true
  where v.id = p_venue_id
  group by v.id, t_title.translated_text, t_desc.translated_text, t_district.translated_text, r.name,
           status.is_open, status.next_open_day, status.next_open_time,
           status.today_open_time, status.today_close_time, status.today_is_closed;
$function$;
