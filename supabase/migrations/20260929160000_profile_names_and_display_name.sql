-- Diners now give a first and last name at sign-up, can set a username in
-- Settings, and choose which of the two others see when they book or
-- review ("Ana Beridze" or "@ana_b").
--
--   first_name / last_name  what the diner typed.
--   full_name               kept as "first last" by a trigger, so every
--                           existing reader of full_name (partner/admin
--                           apps, staff roster) keeps working unchanged.
--   name_display            'full_name' (default) or 'username'.
--   public_name             the one name other people see, derived by the
--                           database so no reader can get the choice wrong:
--                           '@username' when chosen and set, else full_name.
--
-- username itself already exists (added for partner staff logins, with a
-- format check and a case-insensitive unique index); diners reuse it.

alter table public.profiles
  add column if not exists first_name text,
  add column if not exists last_name text,
  add column if not exists name_display text not null default 'full_name';

alter table public.profiles
  drop constraint if exists profiles_name_display_check;
alter table public.profiles
  add constraint profiles_name_display_check
  check (name_display in ('full_name', 'username'));

alter table public.profiles
  drop constraint if exists profiles_name_length_check;
alter table public.profiles
  add constraint profiles_name_length_check
  check (char_length(first_name) <= 50 and char_length(last_name) <= 50);

-- Keeps full_name = "first last" whenever either part is set. Rows that
-- only ever set full_name directly (staff accounts made in the partner
-- app) never set first/last, so they're untouched.
create or replace function public.profiles_sync_full_name()
returns trigger
language plpgsql
set search_path = public
as $function$
begin
  new.first_name := nullif(btrim(new.first_name), '');
  new.last_name := nullif(btrim(new.last_name), '');
  if new.first_name is not null or new.last_name is not null then
    new.full_name := concat_ws(' ', new.first_name, new.last_name);
  end if;
  return new;
end;
$function$;

drop trigger if exists profiles_sync_full_name on public.profiles;
create trigger profiles_sync_full_name
  before insert or update of first_name, last_name on public.profiles
  for each row execute function public.profiles_sync_full_name();

-- Derived after the trigger above has settled full_name.
alter table public.profiles drop column if exists public_name;
alter table public.profiles
  add column public_name text generated always as (
    case
      when name_display = 'username' and username is not null
        then '@' || username
      else nullif(btrim(full_name), '')
    end
  ) stored;

-- Existing diners: split the name they already have into first/last
-- (first word / the rest) so Settings shows it in the new fields.
update public.profiles
set first_name = split_part(btrim(full_name), ' ', 1),
    last_name = nullif(
      btrim(substr(btrim(full_name), length(split_part(btrim(full_name), ' ', 1)) + 1)),
      ''
    )
where role = 'customer'
  and first_name is null
  and last_name is null
  and nullif(btrim(full_name), '') is not null;

-- New sign-ups: first/last name (and phone, as before) arrive as sign-up
-- metadata. Client-supplied, so trimmed and length-capped; the trigger
-- above then builds full_name from them.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_phone text := nullif(trim(new.raw_user_meta_data ->> 'phone'), '');
  v_first text := left(nullif(btrim(new.raw_user_meta_data ->> 'first_name'), ''), 50);
  v_last text := left(nullif(btrim(new.raw_user_meta_data ->> 'last_name'), ''), 50);
begin
  if v_phone is not null and v_phone !~ '^\+[0-9]{8,15}$' then
    v_phone := null;
  end if;

  insert into public.profiles (id, role, phone, first_name, last_name)
  values (new.id, 'customer', v_phone, v_first, v_last);
  return new;
end;
$function$;

-- Reviews show the diner's chosen public name (anonymous still wins).
create or replace function public.get_venue_reviews(p_venue_id uuid)
returns table(
  id uuid,
  user_id uuid,
  rating smallint,
  comment text,
  created_at timestamp with time zone,
  is_anonymous boolean,
  reviewer_name text
)
language sql
stable
security definer
set search_path to 'public'
as $function$
  select
    r.id,
    r.user_id,
    r.rating,
    r.comment,
    r.created_at,
    r.is_anonymous,
    case
      when r.is_anonymous then 'Anonymous'
      else coalesce(p.public_name, 'Anonymous')
    end as reviewer_name
  from ratings r
  left join profiles p on p.id = r.user_id
  where r.venue_id = p_venue_id
    and not r.is_hidden
  order by r.created_at desc;
$function$;

-- The venue owner's review list (partner app) — same body as before, with
-- the reviewer shown by their chosen public name.
create or replace function public.get_venue_reviews(
  p_venue_id uuid,
  p_kind text,
  p_limit integer,
  p_offset integer
)
returns table(
  review_id uuid,
  stars integer,
  review_text text,
  reviewed_at timestamp with time zone,
  reviewer_name text,
  anonymous boolean,
  review_kind text,
  visit_date date
)
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  if p_kind not in ('all', 'visit', 'booking', 'other') then
    raise exception 'invalid kind';
  end if;

  return query
  select
    x.review_pk,
    x.star_count,
    x.body,
    x.made_at,
    x.reviewer,
    x.is_anon,
    x.kind_of,
    x.visit_day
  from (
    select r.id as review_pk,
           r.rating::integer as star_count,
           r.comment as body,
           r.created_at as made_at,
           case when r.is_anonymous then null else p.public_name end as reviewer,
           r.is_anonymous as is_anon,
           case when r.booking_id is null then 'other'
                when b.status = 'completed' then 'visit'
                else 'booking' end as kind_of,
           case when b.id is not null
                then (b.start_time at time zone 'Asia/Tbilisi')::date end as visit_day
    from public.ratings r
    left join public.bookings b on b.id = r.booking_id
    left join public.profiles p on p.id = r.user_id
    where r.venue_id = p_venue_id
      and not r.is_hidden
  ) x
  where p_kind = 'all' or x.kind_of = p_kind
  order by x.made_at desc, x.review_pk
  limit least(greatest(p_limit, 1), 50)
  offset greatest(p_offset, 0);
end;
$function$;
