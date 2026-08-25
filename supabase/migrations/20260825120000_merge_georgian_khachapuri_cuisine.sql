-- Merges the 'georgian_khachapuri' cuisine into 'georgian'. The two showed
-- up as separate options in every cuisine picker/filter, but khachapuri is
-- a dish within Georgian cuisine, not a distinct cuisine of its own — it
-- read as a confusing near-duplicate of 'georgian' rather than a useful
-- extra choice.
--
-- Idempotent: safe to re-run (e.g. if this migration is replayed against
-- an environment that's already been merged, or never had the row).
do $$
declare
  khachapuri_id uuid;
  georgian_id uuid;
begin
  select id into khachapuri_id from public.cuisines where name = 'georgian_khachapuri';
  select id into georgian_id from public.cuisines where name = 'georgian';

  if khachapuri_id is null then
    -- Nothing to merge — already cleaned up, or never existed here.
    return;
  end if;

  if georgian_id is null then
    -- No separate 'georgian' row to merge into: renaming in place is the
    -- simplest correct outcome (keeps every existing venue/profile
    -- reference intact, since they're all stored by id, not name).
    update public.cuisines set name = 'georgian' where id = khachapuri_id;
    return;
  end if;

  -- Re-point every venue's khachapuri tag to georgian, skipping venues
  -- already tagged georgian (avoids a duplicate-key error on the
  -- venue_cuisines (venue_id, cuisine_id) pair).
  insert into public.venue_cuisines (venue_id, cuisine_id)
  select vc.venue_id, georgian_id
  from public.venue_cuisines vc
  where vc.cuisine_id = khachapuri_id
    and not exists (
      select 1 from public.venue_cuisines existing
      where existing.venue_id = vc.venue_id
        and existing.cuisine_id = georgian_id
    );

  delete from public.venue_cuisines where cuisine_id = khachapuri_id;

  -- Swap 'georgian_khachapuri' for 'georgian' in every diner's saved
  -- cuisine_interests array, de-duplicating in case they'd already
  -- picked both.
  update public.profiles
  set cuisine_interests = (
    select array_agg(distinct c)
    from unnest(
      array_replace(cuisine_interests, 'georgian_khachapuri', 'georgian')
    ) as c
  )
  where 'georgian_khachapuri' = any(cuisine_interests);

  delete from public.cuisines where id = khachapuri_id;
end $$;
