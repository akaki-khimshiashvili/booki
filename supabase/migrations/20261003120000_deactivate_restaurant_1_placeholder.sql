-- Confirmed by the bilingual AI evaluation: this active row was returned to
-- real recommendation requests with the unfinished title "Restaurant 1" and
-- address "avenuue1". Keep the row for historical references, but prevent it
-- from appearing in discovery and AI results until its owner data is fixed.
update public.venues
set is_active = false
where title = 'Restaurant 1'
  and address_line = 'avenuue1';
