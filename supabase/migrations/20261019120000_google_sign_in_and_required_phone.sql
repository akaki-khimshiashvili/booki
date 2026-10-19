-- Google sign-in (native, via signInWithIdToken — see auth_repository.dart)
-- and a mobile number for every diner.
--
-- 1. handle_new_user also reads the name Google sends. An ID-token sign-in
--    carries no first_name/last_name/phone metadata — just Google's
--    profile claims (name/full_name, sometimes given_name/family_name) —
--    so the profile gets a best-effort first/last split the diner can fix
--    on the app's "complete your profile" screen, where the phone number is
--    collected too.
--
-- 2. auth_providers_for_email: which sign-in methods an existing account
--    uses, so the app can send someone back to the method their account
--    was created with ("this email signs in with Google") instead of
--    failing with a bare "invalid credentials", or quietly attaching a
--    Google identity to a password account. Only confirmed accounts count:
--    an unconfirmed sign-up proves nothing about who owns the address, so
--    it must never lock the real owner out of Google sign-in.
--
-- 3. Bookings need a phone on file — venues use it to reach the diner.
--    The app collects it right after sign-in; this is the backstop for
--    anything that skips the app (the API called directly). Manual/staff
--    bookings insert with user_id null and carry their own guest_phone, so
--    they're exempt.
--
-- profiles.phone itself stays nullable: a Google account's profile row is
-- created (by the trigger below) before the diner has had a chance to type
-- a number. No format constraint either — partner-app staff rows already
-- hold numbers in other formats; diners' numbers are normalized by the app.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_phone text := nullif(btrim(v_meta ->> 'phone'), '');
  v_first text := coalesce(
    nullif(btrim(v_meta ->> 'first_name'), ''),
    nullif(btrim(v_meta ->> 'given_name'), '')
  );
  v_last text := coalesce(
    nullif(btrim(v_meta ->> 'last_name'), ''),
    nullif(btrim(v_meta ->> 'family_name'), '')
  );
  v_full text := coalesce(
    nullif(btrim(v_meta ->> 'full_name'), ''),
    nullif(btrim(v_meta ->> 'name'), '')
  );
begin
  if v_phone is not null and v_phone !~ '^\+[0-9]{8,15}$' then
    v_phone := null;
  end if;

  -- Only a single display name came through: first word / the rest, the
  -- same split the profile_names migration used for existing diners.
  if v_first is null and v_last is null and v_full is not null then
    v_first := split_part(v_full, ' ', 1);
    v_last := nullif(btrim(substr(v_full, length(v_first) + 1)), '');
  end if;

  insert into public.profiles (id, role, phone, first_name, last_name)
  values (new.id, 'customer', v_phone, left(v_first, 50), left(v_last, 50));
  return new;
end;
$function$;

-- Returns e.g. {email}, {google} or {email,google}; empty when there's no
-- confirmed account for the address. 'email' means the account has a
-- password, whether or not GoTrue recorded an email identity for it.
create or replace function public.auth_providers_for_email(p_email text)
returns text[]
language sql
stable
security definer
set search_path = ''
as $function$
  with u as (
    select id, encrypted_password
    from auth.users
    where lower(email) = lower(btrim(p_email))
      and email_confirmed_at is not null
      and deleted_at is null
  )
  select coalesce(array_agg(distinct provider order by provider), '{}')
  from (
    select i.provider
    from auth.identities i
    join u on u.id = i.user_id
    union all
    select 'email' from u where coalesce(u.encrypted_password, '') <> ''
  ) providers;
$function$;

revoke all on function public.auth_providers_for_email(text) from public;
grant execute on function public.auth_providers_for_email(text) to anon, authenticated;

create or replace function public.enforce_booking_phone()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
begin
  if new.user_id is null then
    return new;
  end if;

  if not exists (
    select 1 from public.profiles
    where id = new.user_id
      and nullif(btrim(phone), '') is not null
  ) then
    raise exception 'phone_required: add a mobile number to your profile before booking';
  end if;
  return new;
end;
$function$;

drop trigger if exists enforce_booking_phone on public.bookings;
create trigger enforce_booking_phone
  before insert on public.bookings
  for each row execute function public.enforce_booking_phone();
