-- Adds cuisine-interest onboarding to profiles.
--
-- cuisine_interests: cuisine *names* (public.cuisines.name, e.g. 'georgian',
--   'italian') the user picked on the first-login onboarding screen — text,
--   not cuisine ids, to match the convention the rest of the app already
--   uses for cuisine filtering (see allCuisinesProvider / Venue.cuisines,
--   both plain name strings, never ids). Empty array if they skipped or
--   picked none — distinct from `interests_onboarded = false`, which means
--   they haven't been shown the screen at all yet.
-- interests_onboarded: true once the user has been through the onboarding
--   screen at least once (whether they picked interests or skipped), so the
--   app never shows it again automatically. Changing interests later from
--   Settings/Home does not touch this flag.
alter table public.profiles
  add column if not exists cuisine_interests text[] not null default '{}',
  add column if not exists interests_onboarded boolean not null default false;

comment on column public.profiles.cuisine_interests is
  'Cuisine names (public.cuisines.name) the user selected as interests. Empty array = none selected / skipped.';
comment on column public.profiles.interests_onboarded is
  'True once the user has completed or skipped the first-login cuisine-interest picker.';
