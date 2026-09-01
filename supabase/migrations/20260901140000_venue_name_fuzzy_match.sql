-- Fuzzy venue-name lookup for booking (check_seat_availability), as a
-- last-resort fallback after the substring-matching stages already in
-- ai-chat/index.ts. Confirmed live: a real diner asked to book "keto da
-- kote" — the real venue "Keto & Kote" exists, but every substring stage
-- failed to match it, and the assistant wrongly told them it doesn't
-- exist.
--
-- pg_trgm (already installed), not the whole-document semantic
-- embedding used for discovery search — tested both against this exact
-- scenario locally before choosing: matching a possibly-misspelled
-- PROPER NAME against a list of short venue titles is a job pg_trgm's
-- trigram similarity is built for, whereas comparing a 2-3 word name
-- fragment against a whole compiled venue document (atmosphere, dishes,
-- everything) via cosine similarity diluted the match into noise —
-- "ketto and cotte" against Keto & Kote's real document scored only
-- ~0.21 semantic similarity (would need a suspiciously low threshold to
-- ever fire), vs. 0.75 trigram similarity for the real historical typo
-- and 0.25 for a much more heavily mangled one. This also has no
-- dependency on the venue actually having been embedded yet, unlike the
-- semantic route.
create index if not exists venues_title_trgm_idx
  on public.venues using gin (title gin_trgm_ops);

create or replace function public.match_venue_by_name(
  p_name text,
  p_min_similarity real default 0.3 -- pg_trgm's own documented default
                                     -- "similar enough" threshold (same
                                     -- one the % operator uses) — not a
                                     -- number invented for this function.
)
returns table(venue_id uuid, title text, similarity real)
language sql
stable
as $$
  select v.id as venue_id, v.title, similarity(v.title, p_name) as similarity
  from venues v
  where v.is_active = true
    and similarity(v.title, p_name) >= p_min_similarity
  order by similarity(v.title, p_name) desc
  limit 1;
$$;
