-- The app can now be browsed without an account (guests are the `anon`
-- role). Audited every read the app makes, as a signed-out guest against
-- the live API:
--
--   Already public and correct for guests (no change needed):
--     venues (active), venue_hours, venue_cuisines, venue_categories,
--     cuisines, regions, translations, media, venue_dishes,
--     venue_dish_categories, seats, seat_photos, venue_offers, the
--     venue-media storage bucket, and the get_venues / get_venue_detail /
--     get_venue_media / get_venue_map_pins / get_offers / get_districts /
--     get_venues_coordinates_batch / get_seat_booking_windows RPCs.
--     Reviews via get_venue_reviews return all 24 visible reviews on
--     active venues, the same count the database has.
--
--   Fixed here:
--     1. ratings: the "Anyone can view public ratings" policy let anyone
--        with the public key select every visible review row directly —
--        including user_id and booking_id on reviews posted as
--        *anonymous*, so an "anonymous" review could be tied back to the
--        account that wrote it. Nothing needs that: the app reads reviews
--        only through get_venue_reviews (SECURITY DEFINER), and both edge
--        functions that read ratings use the service role. Direct reads
--        are now limited to your own reviews.
--     2. get_venue_reviews(uuid): returned every reviewer's user_id. The
--        app only needs it to recognise *your* review (edit/delete), so
--        other people's rows now carry the nil UUID instead. Nil rather
--        than null so already-installed app builds (which parse user_id
--        as a non-null string) keep working; it never matches a real
--        user, so nobody's review is mistaken for yours.
--     3. get_venue_reviews(uuid, text, int, int) is the venue owner's
--        review list; it already refuses non-owners, but guests had
--        EXECUTE on it. Now signed-in users only.
--     4. venues had two identical public-read policies; one is dropped.
--
--   Deliberately left private: profiles, bookings, favorites, chats,
--   venue_closed_dates (holds which staff member added each date, and
--   the app doesn't read it).

-- 1. ratings: own rows only for direct reads.
drop policy if exists "Anyone can view public ratings" on public.ratings;
drop policy if exists "Users can view their own ratings" on public.ratings;
create policy "Users can view their own ratings"
  on public.ratings
  for select
  using (auth.uid() = user_id);

-- 2. Public review list: reviewer id only for the caller's own review.
create or replace function public.get_venue_reviews(p_venue_id uuid)
returns table(
  id uuid,
  user_id uuid,
  rating smallint,
  comment text,
  created_at timestamp with time zone,
  is_anonymous boolean,
  reviewer_name text
)
language sql
stable
security definer
set search_path to 'public'
as $function$
  select
    r.id,
    case
      when auth.uid() is not null and r.user_id = auth.uid() then r.user_id
      else '00000000-0000-0000-0000-000000000000'::uuid
    end as user_id,
    r.rating,
    r.comment,
    r.created_at,
    r.is_anonymous,
    case
      when r.is_anonymous then 'Anonymous'
      else coalesce(p.public_name, 'Anonymous')
    end as reviewer_name
  from ratings r
  left join profiles p on p.id = r.user_id
  where r.venue_id = p_venue_id
    and not r.is_hidden
  order by r.created_at desc;
$function$;

grant execute on function public.get_venue_reviews(uuid) to anon, authenticated;

-- 3. Owner review list: not callable by guests.
revoke execute on function public.get_venue_reviews(uuid, text, integer, integer)
  from public, anon;
grant execute on function public.get_venue_reviews(uuid, text, integer, integer)
  to authenticated;

-- 4. Duplicate of "Anyone can view active venues".
drop policy if exists "Public can view active venues" on public.venues;
