-- One-off closures (a holiday, a private event) that override the venue's
-- regular weekly hours for that exact calendar date only -- each row is a
-- single specific date including its year, never a recurring rule, so
-- closing e.g. Easter 2026 has no effect on any other date or year.
-- venue_hours stays the source of truth for the normal weekly schedule.
create table public.venue_closed_dates (
  id uuid primary key default gen_random_uuid(),
  venue_id uuid not null references public.venues(id) on delete cascade,
  closed_date date not null,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint venue_closed_dates_unique unique (venue_id, closed_date)
);

alter table public.venue_closed_dates enable row level security;

create policy "Staff can view their venue's closed dates"
  on public.venue_closed_dates for select
  using (owns_venue(venue_id));

-- Same tier as offers: owners and managers can open/close dates, plain
-- "staff" can't.
create policy "Owners and managers can manage their venue's closed dates"
  on public.venue_closed_dates for all
  using (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_closed_dates.venue_id
        and vs.user_id = auth.uid()
        and vs.role in ('owner', 'manager')
    )
  )
  with check (
    exists (
      select 1 from public.venue_staff vs
      where vs.venue_id = venue_closed_dates.venue_id
        and vs.user_id = auth.uid()
        and vs.role in ('owner', 'manager')
    )
  );
