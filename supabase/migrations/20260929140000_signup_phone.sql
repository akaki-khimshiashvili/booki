-- A mobile number is now required to sign up in the app (see
-- login_screen.dart). The app sends it as sign-up metadata
-- (raw_user_meta_data.phone), already normalized to +<country><number>;
-- this copies it into profiles.phone as the profile row is created.
--
-- It has to happen here, not from the app: with email confirmation on,
-- a new user has no session until they confirm, so the app can't write
-- their profile row through RLS at sign-up time.
--
-- Otherwise identical to the existing handle_new_user (same role default).
-- Metadata is client-supplied, so it's only kept if it has the shape the
-- app produces (a + and 8-15 digits); anything else is stored as null
-- rather than trusted. Sign-ups that don't send a phone (Google/Facebook)
-- keep working exactly as before, with phone left null.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_phone text := nullif(trim(new.raw_user_meta_data ->> 'phone'), '');
begin
  if v_phone is not null and v_phone !~ '^\+[0-9]{8,15}$' then
    v_phone := null;
  end if;

  insert into public.profiles (id, role, phone)
  values (new.id, 'customer', v_phone);
  return new;
end;
$function$;
