-- Removes the demo offers inserted by seed_demo_offers.sql (fixed ids
-- 00000000-0000-4000-a000-0000000000NN). Real offers are untouched.
delete from public.venue_offers
where id::text like '00000000-0000-4000-a000-%';
