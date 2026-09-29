-- Owner dashboard, part 5: guest reviews.
--
-- Reviews live in public.ratings (1-5 stars, optional comment, optional
-- link to the booking they came from). The diner app publishes them, but
-- reviewer names sit behind profiles RLS, so the owner's view goes
-- through SECURITY DEFINER functions (owner-only) that honour the same
-- rules the app does: hidden reviews are never shown, and an anonymous
-- review never exposes a name.
--
-- Each review gets a "kind":
--   visit   -- linked to a booking staff marked completed (left after a
--              real visit)
--   booking -- linked to a booking that wasn't completed (left after
--              booking, before or without a completed visit)
--   other   -- not linked to any booking

create or replace function public.get_venue_reviews_summary(p_venue_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_result jsonb;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  with rv as (
    select r.rating as stars,
           case when r.booking_id is null then 'other'
                when b.status = 'completed' then 'visit'
                else 'booking' end as kind
    from public.ratings r
    left join public.bookings b on b.id = r.booking_id
    where r.venue_id = p_venue_id
      and not r.is_hidden
  )
  select jsonb_build_object(
    'total', (select count(*) from rv),
    'average', (select round(avg(stars)::numeric, 2) from rv),
    'distribution', jsonb_build_object(
      '1', (select count(*) from rv where stars = 1),
      '2', (select count(*) from rv where stars = 2),
      '3', (select count(*) from rv where stars = 3),
      '4', (select count(*) from rv where stars = 4),
      '5', (select count(*) from rv where stars = 5)
    ),
    'kinds', jsonb_build_object(
      'visit', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'visit'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'visit')),
      'booking', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'booking'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'booking')),
      'other', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'other'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'other'))
    )
  ) into v_result;

  return v_result;
end;
$$;

grant execute on function public.get_venue_reviews_summary(uuid) to authenticated;

-- Newest first, paged (limit/offset) so the page can "load more".
create or replace function public.get_venue_reviews(
  p_venue_id uuid,
  p_kind text,
  p_limit integer,
  p_offset integer
)
returns table (
  review_id uuid,
  stars integer,
  review_text text,
  reviewed_at timestamptz,
  reviewer_name text,
  anonymous boolean,
  review_kind text,
  visit_date date
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_kind not in ('all', 'visit', 'booking', 'other') then
    raise exception 'invalid kind';
  end if;

  return query
  select
    x.review_pk,
    x.star_count,
    x.body,
    x.made_at,
    x.reviewer,
    x.is_anon,
    x.kind_of,
    x.visit_day
  from (
    select r.id as review_pk,
           r.rating::integer as star_count,
           r.comment as body,
           r.created_at as made_at,
           case when r.is_anonymous then null else nullif(btrim(p.full_name), '') end as reviewer,
           r.is_anonymous as is_anon,
           case when r.booking_id is null then 'other'
                when b.status = 'completed' then 'visit'
                else 'booking' end as kind_of,
           case when b.id is not null
                then (b.start_time at time zone 'Asia/Tbilisi')::date end as visit_day
    from public.ratings r
    left join public.bookings b on b.id = r.booking_id
    left join public.profiles p on p.id = r.user_id
    where r.venue_id = p_venue_id
      and not r.is_hidden
  ) x
  where p_kind = 'all' or x.kind_of = p_kind
  order by x.made_at desc, x.review_pk
  limit least(greatest(p_limit, 1), 50)
  offset greatest(p_offset, 0);
end;
$$;

grant execute on function public.get_venue_reviews(uuid, text, integer, integer) to authenticated;
