-- Offers now carry separate English and Georgian content instead of one
-- language-agnostic title/description. Table has no real rows yet, so
-- this restructures in place rather than adding a migration path for
-- old data.
alter table public.venue_offers drop constraint venue_offers_title_length;

alter table public.venue_offers rename column title to title_en;
alter table public.venue_offers rename column description_html to description_en_html;
alter table public.venue_offers alter column title_en drop not null;

alter table public.venue_offers add column title_ka text;
alter table public.venue_offers add column description_ka_html text;

alter table public.venue_offers
  add constraint venue_offers_title_en_length check (char_length(title_en) <= 100),
  add constraint venue_offers_title_ka_length check (char_length(title_ka) <= 100),
  -- Each language is all-or-nothing: a title with no description (or vice
  -- versa) isn't a valid translation of the offer -- but a whole language
  -- can be skipped entirely (both null) if the other one is filled in.
  add constraint venue_offers_en_complete check ((title_en is null) = (description_en_html is null)),
  add constraint venue_offers_ka_complete check ((title_ka is null) = (description_ka_html is null)),
  add constraint venue_offers_at_least_one_lang check (title_en is not null or title_ka is not null);
