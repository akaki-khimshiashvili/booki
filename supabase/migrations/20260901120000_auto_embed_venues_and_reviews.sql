-- Automatic venue re-embedding, from the database layer instead of client
-- code — so it fires no matter which app writes the data (the owner
-- partner panel, the admin dashboard, or anything else added later), and
-- doesn't depend on any of them remembering to call the embedding
-- function after a save.
--
-- Investigation before this migration (see chat) found: generate-venue-
-- embedding was only ever called explicitly, by an authenticated caller,
-- and nothing in the database triggered it. Live evidence — every one of
-- the 110 venues had updated_at == created_at (never actually edited
-- since creation) and one brand-new venue had no embedding at all —
-- showed there's no reliable guarantee today that a save keeps the AI's
-- knowledge of a venue in sync.
--
-- Design: writes to venues/venue_dishes/venue_dish_categories/
-- venue_seating_areas/venue_cuisines/venue_audience_tags queue that venue
-- in pending_venue_embeddings (idempotent — ON CONFLICT DO NOTHING, so N
-- rapid writes to the same venue collapse into one queue entry). A
-- pg_cron job sweeps that queue once a minute, calling the
-- generate-venue-embedding edge function once per venue via pg_net — this
-- coalesces a single "save profile" action that touches several tables
-- (venue row + several dishes + seating areas in one go) into one
-- embedding call instead of one per row written, and keeps the actual
-- OpenAI round-trip off the critical path of the owner's save.
--
-- Reviews: once a venue's post-booking feedback (ratings.is_hidden with a
-- booking_id — see 20260805120000_booking_feedback.sql) crosses each new
-- multiple of 100, it's queued the same way. generate-venue-embedding
-- itself (see the accompanying edge function change) independently checks
-- the venue's current qualifying-review count whenever it runs and folds
-- a "what diners are saying" section into the compiled document once
-- there are 100+ — decoupled from *why* this run was triggered, so a
-- venue that crossed 100 reviews still gets that section next time it's
-- re-embedded for any reason (a profile edit, say), not only at the exact
-- 100th-review event.

-- ---------------------------------------------------------------------------
-- pg_net: lets a SQL function make an HTTP call (to the edge function)
-- ---------------------------------------------------------------------------
create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------------------
-- Shared secret for the internal (pg_net -> edge function) call path.
-- Kept separate from the service-role key on purpose — this secret can
-- only ever do one thing (trigger a single venue's re-embedding), so a
-- leak of it has a far smaller blast radius than a leak of the key that
-- bypasses every RLS policy in the project. The matching value is set as
-- the generate-venue-embedding function's INTERNAL_EMBEDDING_SECRET env
-- var (outside this migration — see deploy notes). The value is never
-- written here: a fresh database gets a random one, which must then be
-- copied into INTERNAL_EMBEDDING_SECRET (or both set to a new value with
-- vault.update_secret + `supabase secrets set`).
select vault.create_secret(
  encode(extensions.gen_random_bytes(32), 'hex'),
  'internal_embedding_secret',
  'Shared secret so process_pending_venue_embeddings (pg_net) can call generate-venue-embedding without a user session.'
);

-- ---------------------------------------------------------------------------
-- Queue table. RLS enabled with zero policies — nothing but a
-- SECURITY DEFINER trigger function ever needs to touch it, so there's no
-- role this should be reachable from directly (not even service_role
-- needs direct access; everything goes through queue_venue_embedding()).
-- ---------------------------------------------------------------------------
create table if not exists public.pending_venue_embeddings (
  venue_id uuid primary key references public.venues(id) on delete cascade,
  queued_at timestamptz not null default now()
);
alter table public.pending_venue_embeddings enable row level security;

create or replace function public.queue_venue_embedding(p_venue_id uuid)
returns void
language sql
security definer
set search_path to 'public'
as $$
  insert into pending_venue_embeddings (venue_id)
  values (p_venue_id)
  on conflict (venue_id) do nothing;
$$;

-- ---------------------------------------------------------------------------
-- venues: only the columns that actually feed compileVenueDocument() —
-- deliberately NOT every column. rating_avg/rating_count are updated by
-- update_venue_rating/refresh_venue_rating on every public review, which
-- would otherwise queue a pointless re-embed of unchanged profile text on
-- every single review; cover-image/social-link/contact columns aren't
-- part of the compiled document at all.
-- ---------------------------------------------------------------------------
create or replace function public.trg_queue_embedding_from_venues()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  perform queue_venue_embedding(new.id);
  return null;
end;
$$;

drop trigger if exists trg_venues_queue_embedding on public.venues;
create trigger trg_venues_queue_embedding
after insert or update of
  title, description, primary_category, district_id, address_line,
  price_tier, story, differentiator, atmosphere_description,
  specialization_text, dietary_notes, bar_program_description,
  capacity_estimate, reservation_policy, seating_notes, parking_info,
  amenities, avg_wait_time_minutes
on public.venues
for each row execute function public.trg_queue_embedding_from_venues();

-- ---------------------------------------------------------------------------
-- Child profile tables: every write is relevant to the compiled document,
-- so no column filter needed here the way venues needed one. DELETE
-- included — removing a dish/seating area/cuisine tag changes what the
-- document should say just as much as adding one does.
-- ---------------------------------------------------------------------------
create or replace function public.trg_queue_embedding_from_venue_child()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  perform queue_venue_embedding(coalesce(new.venue_id, old.venue_id));
  return null;
end;
$$;

drop trigger if exists trg_venue_dishes_queue_embedding on public.venue_dishes;
create trigger trg_venue_dishes_queue_embedding
after insert or update or delete on public.venue_dishes
for each row execute function public.trg_queue_embedding_from_venue_child();

drop trigger if exists trg_venue_dish_categories_queue_embedding on public.venue_dish_categories;
create trigger trg_venue_dish_categories_queue_embedding
after insert or update or delete on public.venue_dish_categories
for each row execute function public.trg_queue_embedding_from_venue_child();

drop trigger if exists trg_venue_seating_areas_queue_embedding on public.venue_seating_areas;
create trigger trg_venue_seating_areas_queue_embedding
after insert or update or delete on public.venue_seating_areas
for each row execute function public.trg_queue_embedding_from_venue_child();

drop trigger if exists trg_venue_cuisines_queue_embedding on public.venue_cuisines;
create trigger trg_venue_cuisines_queue_embedding
after insert or delete on public.venue_cuisines
for each row execute function public.trg_queue_embedding_from_venue_child();

drop trigger if exists trg_venue_audience_tags_queue_embedding on public.venue_audience_tags;
create trigger trg_venue_audience_tags_queue_embedding
after insert or delete on public.venue_audience_tags
for each row execute function public.trg_queue_embedding_from_venue_child();

-- ---------------------------------------------------------------------------
-- Reviews: queue a re-embed the moment a venue's qualifying (hidden,
-- booking-linked — i.e. post-booking feedback, not the public review
-- list) review count crosses each new multiple of 100.
-- ---------------------------------------------------------------------------
create or replace function public.trg_check_review_embedding_milestone()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_count integer;
begin
  if not new.is_hidden or new.booking_id is null then
    return null;
  end if;

  select count(*) into v_count
  from ratings
  where venue_id = new.venue_id and is_hidden and booking_id is not null;

  if v_count >= 100 and v_count % 100 = 0 then
    perform queue_venue_embedding(new.venue_id);
  end if;

  return null;
end;
$$;

drop trigger if exists trg_ratings_review_embedding_milestone on public.ratings;
create trigger trg_ratings_review_embedding_milestone
after insert on public.ratings
for each row execute function public.trg_check_review_embedding_milestone();

-- ---------------------------------------------------------------------------
-- The sweep: processes whatever is currently queued, once a minute.
-- Deletes each row as it's dispatched — if the HTTP call itself later
-- fails inside the edge function, that failure isn't visible to this
-- sweep (net.http_post is fire-and-forget from SQL's side); a venue stuck
-- that way will still self-heal on its next real edit or review
-- milestone, same as before this migration existed.
-- ---------------------------------------------------------------------------
create or replace function public.process_pending_venue_embeddings()
returns void
language plpgsql
security definer
set search_path to 'public, extensions, vault'
as $$
declare
  v_secret text;
  v_row record;
begin
  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'internal_embedding_secret';

  if v_secret is null then
    raise warning 'internal_embedding_secret not found in vault — skipping embedding sweep';
    return;
  end if;

  for v_row in select venue_id from pending_venue_embeddings loop
    perform net.http_post(
      url := 'https://tbcwqeelgzafslcwofrc.supabase.co/functions/v1/generate-venue-embedding',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'X-Internal-Secret', v_secret
      ),
      body := jsonb_build_object('venueId', v_row.venue_id)
    );
    delete from pending_venue_embeddings where venue_id = v_row.venue_id;
  end loop;
end;
$$;

select cron.schedule(
  'process-pending-venue-embeddings',
  '* * * * *',
  $$select public.process_pending_venue_embeddings();$$
);
