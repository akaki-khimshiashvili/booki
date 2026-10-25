-- Fixes from the 2026-10-25 security audit (security-audit-skill run 1).
-- Each section names the finding it closes.
--
--   1. venue-media storage: writes were allowed anywhere in the bucket for
--      any owner/manager of any venue (BOOKI-001).
--   2. venues: owners/managers could publish their own venue (is_active)
--      or rewrite owner_id, skipping admin review (BOOKI-002).
--   3. chat_messages: the unused diner INSERT policy let a diner stuff
--      oversized "user" rows into the AI's history (BOOKI-003).
--   4. Staff roles: owner could be handed out again, and a co-owner could
--      demote/remove the original owner (BOOKI-007).
--   5. ai_chat_ratings: repointing conversation_id allowed unlimited
--      ratings (BOOKI-008).
--   6. documents: scrub verbatim diner feedback already stored there
--      (BOOKI-009; the function no longer stores it).
--   7. Booking rules: venue active, seat bookable, hours + cutoff,
--      created_at, walk-in seat/venue check, staff UPDATE guard
--      (BOOKI-010, NV-003).
--   8. booking_items: the diner's order is locked once confirmed
--      (BOOKI-011), and replace_booking_items() makes an order edit atomic.
--   9. auth_providers_for_email: the global bucket is charged last
--      (BOOKI-012).
--  10. submit_booking_feedback: rating 1..5 and a notes cap (NV-001).
--  11. Venue invites only match a confirmed email (NV-002).
--  12. profiles: role guard on INSERT too, phone format checked (NV-005,
--      BOOKI-010).
--  13. Bookings: diners hide past bookings instead of deleting them, so
--      venue stats and no-show history stay (NV-004).
--  14. process_pending_venue_embeddings: search_path was one quoted
--      identifier, so the cron sweep couldn't resolve its tables.


-- 1. venue-media storage ------------------------------------------------------
-- New uploads go to venues/<venue_id>/... (booki-partner and booki-admin
-- now build every path that way; seat photos always did). The venue is read
-- from the path, so a file can only be written under a venue the caller
-- manages.
--
-- Older files sit under venues/<slug>/, a folder name made from the venue
-- title -- not unique, and empty for a Georgian title -- so it can't say
-- whose a file is. storage_legacy_media_owner records, once, here, which
-- venue's rows referenced each such file; owners/managers of that venue may
-- replace or remove it. It's a snapshot on purpose: a media/dish/offer row
-- added later can point at any path, so live references would let one
-- venue claim another's file. Unreferenced legacy files stay admin-only.
--
-- The admin policies ("Admins can upload/update/delete venue media") are
-- separate permissive policies and are untouched. Live, before this, there
-- were no owner/manager policies at all, so partners couldn't upload.

create or replace function public.storage_path_venue_id(p_name text)
returns uuid
language sql
stable
set search_path = ''
as $$
  select case
    when (storage.foldername(p_name))[1] = 'venues'
     and (storage.foldername(p_name))[2]
         ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then ((storage.foldername(p_name))[2])::uuid
  end;
$$;

grant execute on function public.storage_path_venue_id(text) to authenticated;

create table if not exists public.storage_legacy_media_owner (
  name text not null,
  venue_id uuid not null references public.venues(id) on delete cascade,
  primary key (name, venue_id)
);
alter table public.storage_legacy_media_owner enable row level security;
-- No policies: read only by can_manage_venue_media() below.

insert into public.storage_legacy_media_owner (name, venue_id)
select distinct ref.path, ref.venue_id
from (
  select storage_path as path, venue_id from public.media
  union all
  select photo_path, venue_id from public.venue_dishes
  union all
  select photo_path, venue_id from public.venue_offers
  union all
  select storage_path, venue_id from public.seat_photos
) ref
join storage.objects o on o.bucket_id = 'venue-media' and o.name = ref.path
where ref.path is not null
  and public.storage_path_venue_id(ref.path) is null
on conflict do nothing;

-- May the caller (owner/manager) replace or remove this venue-media file?
create or replace function public.can_manage_venue_media(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case
    when public.storage_path_venue_id(p_name) is not null then
      public.has_venue_role(public.storage_path_venue_id(p_name), array['owner', 'manager'])
    else exists (
      select 1 from public.storage_legacy_media_owner l
      where l.name = p_name
        and public.has_venue_role(l.venue_id, array['owner', 'manager'])
    )
  end;
$$;

revoke all on function public.can_manage_venue_media(text) from public, anon;
grant execute on function public.can_manage_venue_media(text) to authenticated;

drop policy if exists "Owners and managers can upload to their venue's media folder" on storage.objects;
create policy "Owners and managers can upload to their venue's media folder"
  on storage.objects for insert
  with check (
    bucket_id = 'venue-media'
    and public.has_venue_role(public.storage_path_venue_id(name), array['owner', 'manager'])
  );

drop policy if exists "Owners and managers can update their venue's media files" on storage.objects;
create policy "Owners and managers can update their venue's media files"
  on storage.objects for update
  using (
    bucket_id = 'venue-media'
    and public.can_manage_venue_media(name)
  )
  with check (
    bucket_id = 'venue-media'
    and public.can_manage_venue_media(name)
  );

drop policy if exists "Owners and managers can delete their venue's media files" on storage.objects;
create policy "Owners and managers can delete their venue's media files"
  on storage.objects for delete
  using (
    bucket_id = 'venue-media'
    and public.can_manage_venue_media(name)
  );


-- 2. venues: admin-only columns ------------------------------------------------
-- is_active is the admin review switch; owner_id and id are identity.
-- Admins (booki-admin) and server-side code are not affected.

create or replace function public.protect_venue_derived_columns()
returns trigger
language plpgsql
as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.rating_avg := old.rating_avg;
    new.rating_count := old.rating_count;
    new.summary_embedding := old.summary_embedding;

    if not public.is_admin() then
      new.id := old.id;
      new.owner_id := old.owner_id;
      new.is_active := old.is_active;
    end if;
  end if;
  return new;
end;
$$;


-- 3. chat_messages: no direct writes from the app ------------------------------
-- ai-chat writes both sides of every conversation with its service-role
-- client; the app only reads.

drop policy if exists "Users can insert messages in their own conversations" on public.chat_messages;
revoke insert on public.chat_messages from anon, authenticated;


-- 4. Staff roles ----------------------------------------------------------------
-- Owner is granted only through the email invite (restates
-- 20260918145937, which 20260918160000 undid), and an owner's row can't be
-- changed or removed by another owner -- otherwise one promoted co-owner
-- could strip every other owner and take the venue.

create or replace function public.update_venue_staff_role(
  p_venue_id uuid,
  p_target_user_id uuid,
  p_new_role text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_new_role not in ('manager', 'staff') then
    raise exception 'invalid role';
  end if;

  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_target_user_id = auth.uid() then
    raise exception 'cannot change your own role';
  end if;

  if exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = p_target_user_id and vs.role = 'owner'
  ) then
    raise exception 'cannot change another owner''s role';
  end if;

  update public.venue_staff
  set role = p_new_role
  where venue_id = p_venue_id and user_id = p_target_user_id;
end;
$$;

create or replace function public.remove_venue_staff(
  p_venue_id uuid,
  p_target_user_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = auth.uid() and role = 'owner'
  ) then
    raise exception 'not authorized for this venue';
  end if;

  if p_target_user_id = auth.uid() then
    raise exception 'cannot remove yourself';
  end if;

  if exists (
    select 1 from public.venue_staff
    where venue_id = p_venue_id and user_id = p_target_user_id and role = 'owner'
  ) then
    raise exception 'cannot remove another owner';
  end if;

  delete from public.venue_staff
  where venue_id = p_venue_id and user_id = p_target_user_id;
end;
$$;


-- 5. ai_chat_ratings ------------------------------------------------------------
-- An edited rating must still point at one of the diner's own
-- conversations (null included: re-pointing to null and inserting again
-- was an unlimited-ratings loop, since the unique index allows many nulls).

drop policy if exists "Diners change their own rating" on public.ai_chat_ratings;
create policy "Diners change their own rating" on public.ai_chat_ratings
  for update to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.chat_conversations c
      where c.id = conversation_id and c.user_id = auth.uid()
    )
  );


-- 6. documents: scrub stored diner comments --------------------------------------
-- "Diner feedback (...)" is always the document's last section; keep its
-- header line (count + average) and drop the quoted comments after it.
-- generate-venue-embedding no longer stores them on the next run either.

update public.documents
set original_text = regexp_replace(
  original_text, E'(\nDiner feedback \\([^\n]*\\):).*$', E'\\1')
where original_text like E'%\nDiner feedback (%';

update public.document_chunks
set chunk_text = regexp_replace(
      chunk_text, E'(\nDiner feedback \\([^\n]*\\):).*$', E'\\1'),
    chunk_text_en = regexp_replace(
      chunk_text_en, E'(\nDiner feedback \\([^\n]*\\):).*$', E'\\1')
where chunk_text like E'%\nDiner feedback (%'
   or chunk_text_en like E'%\nDiner feedback (%';


-- 7. Booking rules ----------------------------------------------------------------

-- Whether a booking may start at p_start: within the venue's session for
-- that Tbilisi day (or the overnight tail of the previous day's), no later
-- than closing minus the venue's booking_cutoff_minutes. Like the app
-- (computeBookingWindow), it doesn't refuse a time before opening on an
-- open day. Closed dates are refused by enforce_booking_not_on_closed_date.
create or replace function public.venue_booking_time_allowed(
  p_venue_id uuid,
  p_start timestamptz
)
returns boolean
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_local timestamp := p_start at time zone 'Asia/Tbilisi';
  v_date date := (p_start at time zone 'Asia/Tbilisi')::date;
  v_cutoff interval;
  v_day date;
  v_hours record;
  v_close timestamp;
begin
  select make_interval(mins => v.booking_cutoff_minutes)
    into v_cutoff
    from venues v where v.id = p_venue_id;
  if v_cutoff is null then
    return false;
  end if;

  -- i = 1: yesterday's session, if it runs past midnight into p_start's day.
  for i in 0..1 loop
    v_day := v_date - i;
    continue when public.venue_is_closed_on(p_venue_id, v_day);

    select oh.open_time, oh.close_time, oh.is_closed
      into v_hours
      from venue_hours oh
      where oh.venue_id = p_venue_id
        and oh.day_of_week = extract(dow from v_day)::smallint;
    continue when not found or v_hours.is_closed or v_hours.close_time is null;

    v_close := v_day + v_hours.close_time;
    if v_hours.open_time is not null and v_hours.close_time <= v_hours.open_time then
      v_close := v_close + interval '1 day';  -- overnight session
    end if;
    continue when i = 1 and v_close <= v_date::timestamp;

    if v_local <= v_close - v_cutoff then
      return true;
    end if;
  end loop;

  return false;
end;
$$;

revoke all on function public.venue_booking_time_allowed(uuid, timestamptz) from public, anon;
grant execute on function public.venue_booking_time_allowed(uuid, timestamptz)
  to authenticated, service_role;

create or replace function public.enforce_booking_rules()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  max_active constant integer := 5;
  v_active integer;
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  new.created_at := now();

  -- A walk-in added by venue staff: no diner account behind it.
  if new.user_id is null then
    if not exists (
      select 1 from venue_staff vs
      where vs.venue_id = new.venue_id and vs.user_id = auth.uid()
    ) then
      raise exception 'not authorized for this venue';
    end if;
    -- Seat availability is checked per seat across venues, so a seat from
    -- another venue here would block that venue's diners.
    if not exists (
      select 1 from seats s where s.id = new.seat_id and s.venue_id = new.venue_id
    ) then
      raise exception 'seat not found at this venue';
    end if;
    return new;
  end if;

  if new.user_id is distinct from auth.uid() then
    raise exception 'bookings can only be made for your own account';
  end if;

  -- Only ever a request; the venue confirms or declines it.
  new.status := 'pending';
  new.responded_at := null;
  new.responded_by := null;
  new.decline_reason := null;
  new.decline_note := null;
  new.guest_name := null;
  new.guest_phone := null;
  new.guest_confirmed_at := null;
  new.feedback_prompted_at := null;

  if not exists (
    select 1 from seats s
    where s.id = new.seat_id and s.venue_id = new.venue_id and s.is_bookable
  ) then
    raise exception 'seat not found at this venue';
  end if;

  if not exists (select 1 from venues v where v.id = new.venue_id and v.is_active) then
    raise exception 'venue_inactive: this venue isn''t taking bookings';
  end if;

  if new.party_size is null or new.party_size < 1 or new.party_size > 50 then
    raise exception 'invalid party size';
  end if;

  if new.start_time is null
     or new.start_time < now() - interval '15 minutes'
     or new.start_time > now() + interval '30 days' then
    raise exception 'invalid booking time';
  end if;

  if not public.venue_booking_time_allowed(new.venue_id, new.start_time) then
    raise exception 'outside_booking_hours: the venue doesn''t take bookings at that time';
  end if;

  select count(*) into v_active
  from bookings b
  where b.user_id = new.user_id
    and b.status in ('pending', 'confirmed')
    and b.end_time >= now();
  if v_active >= max_active then
    raise exception 'booking_limit_reached: you already have % active bookings', max_active;
  end if;

  new.end_time := booking_slot_end_time(new.seat_id, new.start_time);
  return new;
end;
$$;

-- Staff respond to bookings with a plain UPDATE. They may change its state,
-- not whose or which venue's booking it is, and a seat change stays inside
-- the booking's own venue.
create or replace function public.guard_booking_update()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  if new.venue_id is distinct from old.venue_id
     or new.user_id is distinct from old.user_id
     or new.created_at is distinct from old.created_at then
    raise exception 'booking_readonly: a booking''s venue, diner and creation time can''t be changed'
      using errcode = '42501';
  end if;

  if new.seat_id is distinct from old.seat_id and not exists (
    select 1 from seats s where s.id = new.seat_id and s.venue_id = new.venue_id
  ) then
    raise exception 'seat not found at this venue';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_booking_update on public.bookings;
create trigger trg_guard_booking_update
  before update on public.bookings
  for each row execute function public.guard_booking_update();


-- 8. booking_items ------------------------------------------------------------------
-- The diner can edit the food order only while the request is pending; once
-- the venue confirms, the order it confirmed is the one that stands.

create or replace function public.guard_booking_item()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  v_booking_status text;
  v_booking_venue uuid;
  v_dish_name text;
  v_dish_price numeric;
  v_dish_venue uuid;
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return coalesce(new, old);
  end if;

  if tg_op = 'DELETE' then
    select b.status into v_booking_status
      from bookings b where b.id = old.booking_id;
    -- No booking row: it's being deleted itself, so this is its cascade.
    if found and v_booking_status <> 'pending' then
      raise exception 'booking_items_locked: this booking''s food order can no longer be changed';
    end if;
    return old;
  end if;

  if tg_op = 'UPDATE' then
    if (new.id, new.booking_id, new.venue_id, new.dish_id, new.dish_name,
        new.unit_price, new.quantity, new.created_at)
       is distinct from
       (old.id, old.booking_id, old.venue_id, old.dish_id, old.dish_name,
        old.unit_price, old.quantity, old.created_at) then
      raise exception 'booking_items_readonly: an order line can''t be edited, only flagged unavailable by the venue';
    end if;
    if new.unavailable is distinct from old.unavailable
       and not owns_venue(new.venue_id) then
      raise exception 'booking_items_readonly: only the venue can flag a dish unavailable';
    end if;
    return new;
  end if;

  -- INSERT
  select b.status, b.venue_id into v_booking_status, v_booking_venue
    from bookings b where b.id = new.booking_id;
  if not found or v_booking_status <> 'pending' then
    raise exception 'booking_items_locked: this booking''s food order can no longer be changed';
  end if;

  if new.dish_id is null then
    raise exception 'booking_items_invalid_dish: pick a dish from the venue''s menu';
  end if;
  select d.name, d.price, d.venue_id into v_dish_name, v_dish_price, v_dish_venue
    from venue_dishes d where d.id = new.dish_id;
  if not found or v_dish_venue is distinct from v_booking_venue then
    raise exception 'booking_items_invalid_dish: that dish isn''t on this venue''s menu';
  end if;

  if new.quantity is null or new.quantity < 1 or new.quantity > 50 then
    raise exception 'booking_items_invalid_quantity: quantity must be between 1 and 50';
  end if;

  new.venue_id := v_booking_venue;
  new.dish_name := v_dish_name;
  new.unit_price := v_dish_price;
  new.unavailable := false;
  return new;
end;
$$;

-- An order edit in one transaction: if any new line is refused, the old
-- order stays instead of being lost (BookingRepository.replaceBookingItems
-- used to delete, then insert, as two requests). SECURITY INVOKER, so RLS
-- and guard_booking_item apply exactly as for direct writes; dish name,
-- price and venue are filled in by that trigger. p_items:
-- [{"dish_id": "...", "quantity": 2}, ...]
create or replace function public.replace_booking_items(
  p_booking_id uuid,
  p_items jsonb
)
returns void
language plpgsql
security invoker
set search_path = public
as $$
begin
  if jsonb_typeof(coalesce(p_items, '[]'::jsonb)) <> 'array' then
    raise exception 'booking_items_invalid: items must be a list';
  end if;

  delete from booking_items where booking_id = p_booking_id;

  insert into booking_items (booking_id, venue_id, dish_id, dish_name, unit_price, quantity)
  select p_booking_id, b.venue_id, (i ->> 'dish_id')::uuid, '', null,
         (i ->> 'quantity')::integer
  from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) i
  cross join (select venue_id from bookings where id = p_booking_id) b;
end;
$$;

revoke all on function public.replace_booking_items(uuid, jsonb) from public, anon;
grant execute on function public.replace_booking_items(uuid, jsonb) to authenticated;


-- 9. auth_providers_for_email: global bucket last -----------------------------------
-- The global counter was charged before the per-IP one, so a single client
-- whose own IP limit was already used up kept filling it, and every other
-- diner got no provider hint. Now only requests that pass the IP and email
-- limits count toward the global backstop.

create or replace function public.auth_providers_for_email(p_email text)
returns text[]
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_headers jsonb := coalesce(
    nullif(current_setting('request.headers', true), '')::jsonb,
    '{}'::jsonb
  );
  v_ip text := coalesce(
    v_headers ->> 'cf-connecting-ip',
    v_headers ->> 'x-real-ip',
    btrim(split_part(v_headers ->> 'x-forwarded-for', ',', 1))
  );
  v_result text[];
begin
  if v_email = '' or length(v_email) > 320 then
    return '{}';
  end if;

  -- Limits: 10 lookups per IP and 5 per email address every 10 minutes,
  -- and 300 a minute in total (a backstop if the IP can't be told apart).
  -- Normal use is one or two lookups per sign-in attempt.
  if (v_ip is not null and v_ip <> ''
      and not public.auth_lookup_allowed('ip:' || v_ip, 10, interval '10 minutes'))
     or not public.auth_lookup_allowed(
          'email:' || md5(v_email), 5, interval '10 minutes')
     or not public.auth_lookup_allowed('global', 300, interval '1 minute') then
    return '{}';
  end if;

  with u as (
    select id, encrypted_password
    from auth.users
    where lower(email) = v_email
      and email_confirmed_at is not null
      and deleted_at is null
  )
  select coalesce(array_agg(distinct provider order by provider), '{}')
  into v_result
  from (
    select i.provider
    from auth.identities i
    join u on u.id = i.user_id
    union all
    select 'email' from u where coalesce(u.encrypted_password, '') <> ''
  ) providers;

  return v_result;
end;
$function$;


-- 10. submit_booking_feedback: validate what it stores --------------------------------
-- It runs as definer, so the 1..5 check in protect_review_verified_columns
-- (anon/authenticated only) never saw these values -- and ai-chat ranks
-- venues by this exact column.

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
  if p_venue_rating is null or p_venue_rating < 1 or p_venue_rating > 5 then
    raise exception 'invalid_rating: a rating must be between 1 and 5';
  end if;
  if p_ai_rating is not null and (p_ai_rating < 1 or p_ai_rating > 10) then
    raise exception 'invalid_rating: the AI rating must be between 1 and 10';
  end if;
  p_notes := nullif(left(btrim(coalesce(p_notes, '')), 1000), '');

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

-- Backstop on the column itself, for every writer. NOT VALID: existing rows
-- aren't re-checked, new and updated ones are.
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.ratings'::regclass and conname = 'ratings_rating_range'
  ) then
    alter table public.ratings
      add constraint ratings_rating_range check (rating between 1 and 5) not valid;
  end if;
end;
$$;


-- 11. Venue invites: confirmed email only -------------------------------------------------
-- Otherwise anyone who signs up with an invited owner's address before
-- they do (if email confirmation is ever off) claims the invite.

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
      select lower(u.email) from auth.users u
      where u.id = auth.uid() and u.email_confirmed_at is not null
    )
  order by vsi.created_at
  limit 1;
$$;

revoke all on function public.my_open_venue_invite_id() from public, anon;


-- 12. profiles: role on INSERT too, and phone format ------------------------------------------
-- handle_new_user (definer) creates every profile row, so an app INSERT
-- only happens if a diner deleted theirs first; it can't pick its role.
-- The phone backstop only checked "not empty"; it must now be the stored
-- format the app writes (normalizePhoneNumber: + and 8-15 digits).

create or replace function public.protect_profile_privileged_columns()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.role := 'customer';
    new.created_at := now();
  elsif new.role is distinct from old.role
     or new.id is distinct from old.id
     or new.created_at is distinct from old.created_at then
    raise exception 'profile_role_readonly: your account role can''t be changed from the app'
      using errcode = '42501';
  end if;

  if new.phone is not null
     and (tg_op = 'INSERT' or new.phone is distinct from old.phone)
     and new.phone !~ '^\+[0-9]{8,15}$' then
    raise exception 'invalid_phone: enter a valid phone number'
      using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_privileged_columns on public.profiles;
create trigger trg_protect_profile_privileged_columns
  before insert or update on public.profiles
  for each row execute function public.protect_profile_privileged_columns();


-- 13. Bookings: hide instead of delete ------------------------------------------------------------
-- A diner deleting a completed or no-show booking erased it from the
-- venue's Booki stats (they recount from live rows) and wiped no-show
-- history. Now the diner hides it from their own list; the row stays.
-- The only booking a diner may still delete is their own pending request
-- (withdrawing it before the venue answers). A trigger rather than a
-- policy change, so it holds whatever the live DELETE policies say.

alter table public.bookings
  add column if not exists hidden_by_customer_at timestamptz;

create or replace function public.hide_my_bookings(p_booking_ids uuid[])
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update bookings b
  set hidden_by_customer_at = now()
  where b.id = any (p_booking_ids)
    and b.user_id = auth.uid()
    and b.hidden_by_customer_at is null
    -- The same rows the app lets a diner clear: not still active.
    and not (b.status in ('pending', 'confirmed') and b.end_time >= now());
end;
$$;

revoke all on function public.hide_my_bookings(uuid[]) from public, anon;
grant execute on function public.hide_my_bookings(uuid[]) to authenticated;

create or replace function public.guard_booking_delete()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return old;
  end if;

  if old.user_id = auth.uid() and old.status <> 'pending' then
    raise exception 'booking_delete_locked: only a pending request can be withdrawn'
      using errcode = '42501';
  end if;
  return old;
end;
$$;

drop trigger if exists trg_guard_booking_delete on public.bookings;
create trigger trg_guard_booking_delete
  before delete on public.bookings
  for each row execute function public.guard_booking_delete();


-- 14b. chat_conversations: UPDATE had no WITH CHECK (live pg_policies), so a
-- diner could set user_id on their own conversation to someone else's id
-- and drop it into that person's chat list.

drop policy if exists "Users can update their own conversations" on public.chat_conversations;
create policy "Users can update their own conversations"
  on public.chat_conversations for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);


-- 14. Embedding sweep search_path --------------------------------------------------------------------
-- 'public, extensions, vault' in quotes is ONE schema name with commas in
-- it, so pending_venue_embeddings never resolved.

alter function public.process_pending_venue_embeddings()
  set search_path = public, extensions, vault;
