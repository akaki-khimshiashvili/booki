-- Seat photos: any number of pictures per seat, uploaded by the venue's
-- owner/manager (booki-partner) or an admin (booki-admin), shown to diners
-- in the Booki app's seat sheet and on the AI's suggested-seat card.
--
-- Files live in the existing public venue-media bucket under
-- venues/<venue_id>/seats/<seat_id>/..., so no new bucket is needed: its
-- public read and owner/manager write policies already cover this path.
-- booki-admin already uploads venue photos to this bucket, but its admin
-- storage policy was never captured in a migration -- the two added at
-- the bottom make sure admins can upload/remove seat photos either way
-- (permissive policies OR together, so a duplicate is harmless).

create table if not exists public.seat_photos (
  id uuid primary key default gen_random_uuid(),
  seat_id uuid not null references public.seats(id) on delete cascade,
  venue_id uuid not null references public.venues(id) on delete cascade,
  storage_path text not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create index if not exists seat_photos_seat_id_idx
  on public.seat_photos (seat_id, sort_order);

-- venue_id is always taken from the seat itself, never trusted from the
-- client -- otherwise a manager of venue A could attach a photo to one of
-- venue B's seats by sending A's venue_id (which their policy allows)
-- alongside B's seat_id. BEFORE triggers run before RLS's WITH CHECK, so
-- the policies below see the corrected value.
create or replace function public.seat_photos_set_venue_id()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  select s.venue_id into new.venue_id from public.seats s where s.id = new.seat_id;
  if new.venue_id is null then
    raise exception 'seat % not found', new.seat_id using errcode = '23503';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_seat_photos_set_venue_id on public.seat_photos;
create trigger trg_seat_photos_set_venue_id
  before insert or update of seat_id, venue_id on public.seat_photos
  for each row execute function public.seat_photos_set_venue_id();

alter table public.seat_photos enable row level security;

drop policy if exists "Anyone can view seat photos" on public.seat_photos;
create policy "Anyone can view seat photos"
  on public.seat_photos for select
  using (true);

-- Seat photos are seat setup, so the same owner + manager rule as adding
-- or removing a seat (see 20260921140000_enforce_role_permissions.sql).
drop policy if exists "Owners and managers can manage their venue's seat photos" on public.seat_photos;
create policy "Owners and managers can manage their venue's seat photos"
  on public.seat_photos for all
  using (public.has_venue_role(venue_id, array['owner', 'manager']))
  with check (public.has_venue_role(venue_id, array['owner', 'manager']));

drop policy if exists "Admins can manage seat photos" on public.seat_photos;
create policy "Admins can manage seat photos"
  on public.seat_photos for all
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Admins can upload seat photos" on storage.objects;
create policy "Admins can upload seat photos"
  on storage.objects for insert
  with check (bucket_id = 'venue-media' and public.is_admin());

drop policy if exists "Admins can delete seat photos" on storage.objects;
create policy "Admins can delete seat photos"
  on storage.objects for delete
  using (bucket_id = 'venue-media' and public.is_admin());
