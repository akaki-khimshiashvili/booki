-- Corrects part of 20260906130000_rls_followup_hardening.sql: the
-- `revoke update (rating_avg, rating_count, summary_embedding) ... from
-- anon, authenticated` in that migration turned out to be a no-op. Verified
-- live: `set role authenticated; update venues set rating_avg = 1 where
-- false;` still succeeds. Column-level REVOKE only removes a column-level
-- grant — it can't override the pre-existing table-level `GRANT ALL ON
-- TABLE venues TO authenticated` (Supabase's project-wide baseline), which
-- alone still permits updating any column. Properly restricting specific
-- columns under a table-level ALL grant would mean revoking table-level
-- UPDATE entirely and re-granting it column-by-column for everything
-- except these three — fragile, and silently wrong again the next time a
-- column is added. A trigger doesn't have that failure mode.
--
-- Design: block only when current_user is anon or authenticated — the two
-- roles PostgREST ever runs requests as for a real client. Every legitimate
-- writer of these columns runs as something else:
--   - update_venue_rating() / refresh_venue_rating() (ratings trigger) are
--     SECURITY DEFINER owned by postgres, so current_user is `postgres`
--     inside them even when a regular user's own review is what triggered
--     the cascade — not `authenticated`.
--   - service_role (edge functions, e.g. generate-venue-embedding) and the
--     `postgres` role (migrations, SQL editor, manual fixes) are untouched.
-- summary_embedding has no current writer anywhere in the codebase at all
-- (checked: no function/trigger references it), so blocking it outright
-- for anon/authenticated costs nothing today and closes a search-ranking
-- manipulation vector if it's ever wired up without this in mind.
create or replace function public.protect_venue_derived_columns()
returns trigger
language plpgsql
as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.rating_avg := old.rating_avg;
    new.rating_count := old.rating_count;
    new.summary_embedding := old.summary_embedding;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_venue_derived_columns on public.venues;
create trigger trg_protect_venue_derived_columns
before update on public.venues
for each row execute function public.protect_venue_derived_columns();
