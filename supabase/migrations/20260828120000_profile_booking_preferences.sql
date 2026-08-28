-- Remembers a diner's booking preferences across conversations, so BookiAI
-- doesn't have to ask "how many people?" / "any seating preference?" again
-- once they've already answered that once in some earlier chat.
--
-- usual_party_size: the group size from the diner's most recent booking
--   request where they actually stated one. Used as a fallback default the
--   next time they ask to book and don't restate a number — never
--   overrides a number they do give this time, and gets refreshed whenever
--   they state a different one.
-- preferred_seat_type: same idea for seating (one of the app's seat_type
--   values — outdoor, window, tv, private_room, bar_counter, standard).
--   Both are nullable: null just means nothing's been learned yet, not
--   "no preference" as a real answer.
alter table public.profiles
  add column if not exists usual_party_size integer,
  add column if not exists preferred_seat_type text;

comment on column public.profiles.usual_party_size is
  'Group size from the diner''s most recent explicit booking request. Fallback default for future bookings when they don''t restate one.';
comment on column public.profiles.preferred_seat_type is
  'Seat type (outdoor/window/tv/private_room/bar_counter/standard) from the diner''s most recent explicit seating preference. Fallback default for future bookings.';
