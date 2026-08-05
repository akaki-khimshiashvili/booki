-- Post-dining feedback: hidden reviews that sharpen AI chat recommendations.
--
-- Adds a second, automatic feedback path alongside the existing public review
-- flow (ratings table, upserted from the venue detail screen). Once a venue
-- releases a seat (bookings.status -> 'completed', set only by the venue-
-- owner side app — see "Owners can respond to their venue's bookings" RLS),
-- the customer app prompts for a 1-5 venue rating, a 1-10 "how good was the
-- AI suggestion" score, and optional notes. Stored in the same ratings table
-- (the venue review system) but flagged is_hidden so it never surfaces in
-- the public review list or moves the public star rating — it exists purely
-- as a verified-diner signal for the ai-chat function to lean on.

-- ---------------------------------------------------------------------------
-- ratings: new columns for hidden, booking-linked feedback
-- ---------------------------------------------------------------------------
alter table ratings add column is_hidden boolean not null default false;
alter table ratings add column booking_id uuid references bookings(id) on delete set null;
alter table ratings add column ai_suggestion_rating smallint;
alter table ratings add constraint ratings_ai_suggestion_rating_check
  check (ai_suggestion_rating is null or (ai_suggestion_rating between 1 and 10));

-- The table had two redundant UNIQUE(venue_id, user_id) constraints backing
-- the public review upsert ("one public review per venue per user, upsert to
-- edit"). Replace both with a partial index scoped to public rows only, so a
-- user can also hold one hidden feedback row per completed booking at the
-- same venue without colliding with their public review (or with each other
-- across repeat visits).
alter table ratings drop constraint ratings_venue_id_user_id_key;
alter table ratings drop constraint ratings_venue_user_unique;
create unique index ratings_venue_user_public_uidx on ratings(venue_id, user_id) where not is_hidden;
create unique index ratings_booking_uidx on ratings(booking_id) where booking_id is not null;

-- Supports the ai-chat function's per-venue aggregate lookup over hidden rows.
create index ratings_hidden_venue_idx on ratings(venue_id) where is_hidden;

-- Hidden rows are only visible to their own author via direct table access
-- (the ai-chat edge function reads via the service-role key, which bypasses
-- RLS entirely regardless of this policy).
drop policy "Anyone can view ratings" on ratings;
create policy "Anyone can view public ratings" on ratings
  for select using (not is_hidden or auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Keep the public rating_avg/rating_count computation blind to hidden rows.
-- ---------------------------------------------------------------------------
create or replace function public.refresh_venue_rating()
returns trigger
language plpgsql
as $function$
begin
  update venues v
  set rating_avg = coalesce((select round(avg(r.rating)::numeric, 1) from ratings r where r.venue_id = coalesce(new.venue_id, old.venue_id) and not r.is_hidden), 0),
      rating_count = (select count(*) from ratings r where r.venue_id = coalesce(new.venue_id, old.venue_id) and not r.is_hidden)
  where v.id = coalesce(new.venue_id, old.venue_id);
  return null;
end;
$function$;

create or replace function public.update_venue_rating()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_id uuid;
begin
  v_id := coalesce(new.venue_id, old.venue_id);

  update venues
  set
    rating_avg = coalesce(
      (select round(avg(rating)::numeric, 2) from ratings where venue_id = v_id and not is_hidden), 0
    ),
    rating_count = (select count(*) from ratings where venue_id = v_id and not is_hidden)
  where id = v_id;

  return null;
end;
$function$;

-- ---------------------------------------------------------------------------
-- Public review list stays blind to hidden rows too.
-- ---------------------------------------------------------------------------
create or replace function public.get_venue_reviews(p_venue_id uuid)
returns table(id uuid, user_id uuid, rating smallint, comment text, created_at timestamp with time zone, is_anonymous boolean, reviewer_name text)
language sql
stable security definer
set search_path to 'public'
as $function$
  select
    r.id,
    r.user_id,
    r.rating,
    r.comment,
    r.created_at,
    r.is_anonymous,
    case
      when r.is_anonymous then 'Anonymous'
      else coalesce(p.full_name, 'Anonymous')
    end as reviewer_name
  from ratings r
  left join profiles p on p.id = r.user_id
  where r.venue_id = p_venue_id
    and not r.is_hidden
  order by r.created_at desc;
$function$;

-- ---------------------------------------------------------------------------
-- bookings: track whether the feedback prompt has already been resolved
-- (submitted or skipped) for a given booking, so it's never shown twice —
-- server-side, so it survives reinstalls/device switches.
-- ---------------------------------------------------------------------------
alter table bookings add column feedback_prompted_at timestamptz;

-- ---------------------------------------------------------------------------
-- Customer-callable RPCs. Both verify the caller owns the booking; the app
-- itself never sets bookings.status directly (only the venue-owner side
-- does, per existing RLS), so "completed" is trusted server state here.
-- ---------------------------------------------------------------------------
create or replace function public.submit_booking_feedback(
  p_booking_id uuid,
  p_venue_rating smallint,
  p_ai_rating smallint default null,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_booking bookings%rowtype;
begin
  select * into v_booking from bookings where id = p_booking_id;

  if v_booking.id is null then
    raise exception 'Booking not found';
  end if;

  if v_booking.user_id is distinct from auth.uid() then
    raise exception 'Not your booking';
  end if;

  if v_booking.status <> 'completed' then
    raise exception 'Booking is not completed yet';
  end if;

  insert into ratings (venue_id, user_id, booking_id, rating, ai_suggestion_rating, comment, is_hidden, is_anonymous)
  values (v_booking.venue_id, v_booking.user_id, p_booking_id, p_venue_rating, p_ai_rating, p_notes, true, false)
  on conflict (booking_id) where booking_id is not null
  do update set
    rating = excluded.rating,
    ai_suggestion_rating = excluded.ai_suggestion_rating,
    comment = excluded.comment,
    updated_at = now();

  update bookings set feedback_prompted_at = now() where id = p_booking_id;
end;
$function$;

create or replace function public.skip_booking_feedback(p_booking_id uuid)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_booking bookings%rowtype;
begin
  select * into v_booking from bookings where id = p_booking_id;

  if v_booking.id is null then
    raise exception 'Booking not found';
  end if;

  if v_booking.user_id is distinct from auth.uid() then
    raise exception 'Not your booking';
  end if;

  update bookings set feedback_prompted_at = now() where id = p_booking_id;
end;
$function$;
