-- An offer can't run longer than 1 week -- 6 days between start and end
-- (inclusive of both endpoints, that's a 7-calendar-day span).
alter table public.venue_offers
  add constraint venue_offers_max_span check (end_date - start_date <= 6);
