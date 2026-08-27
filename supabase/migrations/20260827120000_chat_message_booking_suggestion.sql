-- Persists whether an assistant chat message included a booking/seat
-- suggestion (ai-chat's ephemeral SuggestedSeatCard). The suggestion's
-- actual details are never stored — a seat suggested minutes ago may no
-- longer be free, so it's recomputed fresh on every request and only ever
-- lives in the client's in-memory state for that turn. Without any trace
-- of it surviving, reopening an old conversation made the card look like
-- it had simply vanished. This flag lets the app show a "your booking
-- request will appear in the Bookings section" placeholder instead.
alter table public.chat_messages
  add column if not exists had_suggested_seat boolean not null default false;
