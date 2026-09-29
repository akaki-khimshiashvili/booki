-- Optional daily time window (e.g. "happy hour, 7pm-midnight") on top of
-- the offer's date range. Both null by default; if set, both are
-- required together -- a start with no end (or vice versa) isn't a
-- valid window. end_time before start_time is allowed on purpose (an
-- overnight window like 22:00-02:00 is legitimate), so there's no
-- ordering check here.
alter table public.venue_offers
  add column start_time time,
  add column end_time time;

alter table public.venue_offers
  add constraint venue_offers_time_window_complete
  check ((start_time is null) = (end_time is null));
