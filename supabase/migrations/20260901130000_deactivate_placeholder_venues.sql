-- Deactivates leftover dev/seed placeholder venues found live in the
-- catalog while auditing AI search precision (see chat) — titles like
-- "restaurant32"/"12e12ed" and addresses like "dasad"/"fasda", still
-- is_active = true, meaning they were genuinely searchable and the AI
-- was confidently stating their placeholder address to real users as
-- fact ("the address is dasad").
--
-- Deactivate (is_active = false), not delete: these rows are known to
-- have been surfaced in real conversations already, so anything that
-- referenced them by id (chat_messages.recommended_venue_ids, any
-- bookings/ratings against them) stays valid; is_active = false is the
-- same flag every read path in this app (search_venues_semantic,
-- CategoryVenuesScreen, the venues RPCs) already filters on, so this is
-- the same lever a real deactivation would use, just applied here
-- directly rather than through a partner-panel toggle.
--
-- Exact title match on the specific rows confirmed live during the
-- audit, not a broad pattern — a heuristic regex risks catching a real
-- venue with an unusual but genuine name; there's no ambiguity risk in
-- listing the exact offenders actually found.
update venues
set is_active = false
where title in (
  '12e12ed',
  'Restaurant2',
  'restaurant3',
  'restaurant4',
  'restaurant5',
  'restaurant6',
  'restaurant32',
  'rest14123434e123124'
);
