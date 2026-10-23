-- Two write paths the live policies left wide open.
--
-- 1. profiles.role -- privilege escalation. "Users can update their own
--    profile" is a plain UPDATE policy (USING auth.uid() = id) and
--    authenticated holds table-level UPDATE, so any signed-in diner could
--    run `update profiles set role = 'admin' where id = auth.uid()` and
--    pass every is_admin() policy in the project. A diner may still edit
--    everything else on their own profile (names, phone, cuisine
--    interests, booking preferences...); role (and id/created_at) can
--    now only be changed by an admin or by server-side code
--    (service_role, SECURITY DEFINER functions such as the staff-invite
--    flow).
--
-- 2. ratings -- fake "verified" feedback. Hidden ratings with a
--    booking_id are the post-visit feedback that ai-chat trusts more than
--    public reviews when ranking venues, and that generate-venue-embedding
--    folds into a venue's description. They're meant to come only from
--    submit_booking_feedback (SECURITY DEFINER, which checks the booking
--    is the diner's own and completed), but the plain insert/update
--    policies let a diner write is_hidden / booking_id /
--    ai_suggestion_rating directly, for any venue, any number of times.
--    From the app, a review is now always a public one: those three
--    columns are reset on insert and can't be changed on update, and the
--    star rating must be 1..5.

create or replace function public.protect_profile_privileged_columns()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  if new.role is distinct from old.role
     or new.id is distinct from old.id
     or new.created_at is distinct from old.created_at then
    raise exception 'profile_role_readonly: your account role can''t be changed from the app'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_privileged_columns on public.profiles;
create trigger trg_protect_profile_privileged_columns
  before update on public.profiles
  for each row execute function public.protect_profile_privileged_columns();

create or replace function public.protect_review_verified_columns()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if current_user not in ('anon', 'authenticated') or is_admin() then
    return new;
  end if;

  if new.rating is null or new.rating < 1 or new.rating > 5 then
    raise exception 'invalid_rating: a rating must be between 1 and 5';
  end if;

  if tg_op = 'INSERT' then
    new.is_hidden := false;
    new.booking_id := null;
    new.ai_suggestion_rating := null;
    return new;
  end if;

  if new.is_hidden is distinct from old.is_hidden
     or new.booking_id is distinct from old.booking_id
     or new.ai_suggestion_rating is distinct from old.ai_suggestion_rating
     or new.user_id is distinct from old.user_id
     or new.venue_id is distinct from old.venue_id
     or new.created_at is distinct from old.created_at then
    raise exception 'review_readonly: only the rating, comment and anonymity of a review can be edited'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_protect_review_verified_columns on public.ratings;
create trigger trg_protect_review_verified_columns
  before insert or update on public.ratings
  for each row execute function public.protect_review_verified_columns();
