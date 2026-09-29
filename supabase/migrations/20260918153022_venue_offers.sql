-- Offers/sales that a venue's owner or manager can create -- shown here
-- for now; a later change will surface these in the diner-facing booki
-- app. "Expired" isn't a stored flag -- it's derived by comparing
-- end_date against today, both here (nothing to do) and in the app (see
-- get-venue-offers.ts), so an offer moves itself into the expired
-- section the moment its end date passes, with no cron/trigger needed.
create table public.venue_offers (
  id uuid primary key default gen_random_uuid(),
  venue_id uuid not null references public.venues(id) on delete cascade,
  title text not null,
  description_html text,
  photo_path text,
  start_date date not null,
  end_date date not null,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint venue_offers_date_range check (end_date >= start_date),
  constraint venue_offers_title_length check (char_length(title) <= 100)
);

create index venue_offers_venue_id_idx on public.venue_offers (venue_id);

alter table public.venue_offers enable row level security;

-- Staff (any role) can look these up -- harmless, and keeps the door
-- open for a future staff-facing view -- but only owners and managers
-- can create, edit, or delete one. Plain "staff" role is intentionally
-- excluded from writes, same restriction as the Staff-tab account tools.
create policy "Staff can view their venue's offers"
  on public.venue_offers for select
  using (owns_venue(venue_id));

create policy "Owners and managers can manage their venue's offers"
  on public.venue_offers for all
  using (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_offers.venue_id
        and vs.user_id = auth.uid()
        and vs.role in ('owner', 'manager')
    )
  )
  with check (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_offers.venue_id
        and vs.user_id = auth.uid()
        and vs.role in ('owner', 'manager')
    )
  );

-- Photo upload for offers reuses the venue-media bucket, but its write
-- policies were owner-only -- a leftover from before managers got the
-- full dashboard (Photos/Venue Profile included, both already let a
-- manager try to upload). Widen all three to include manager so offer
-- pictures (and everything else already exposed to managers) actually
-- work for them, not just owners.
drop policy if exists "Owners can upload to their venue's media folder" on storage.objects;
create policy "Owners and managers can upload to their venue's media folder"
  on storage.objects for insert
  with check (
    bucket_id = 'venue-media'
    and exists (
      select 1 from public.venue_staff vs
      where vs.user_id = auth.uid() and vs.role in ('owner', 'manager')
    )
  );

drop policy if exists "Owners can update their venue's media files" on storage.objects;
create policy "Owners and managers can update their venue's media files"
  on storage.objects for update
  using (
    bucket_id = 'venue-media'
    and exists (
      select 1 from public.venue_staff vs
      where vs.user_id = auth.uid() and vs.role in ('owner', 'manager')
    )
  );

drop policy if exists "Owners can delete their venue's media files" on storage.objects;
create policy "Owners and managers can delete their venue's media files"
  on storage.objects for delete
  using (
    bucket_id = 'venue-media'
    and exists (
      select 1 from public.venue_staff vs
      where vs.user_id = auth.uid() and vs.role in ('owner', 'manager')
    )
  );
