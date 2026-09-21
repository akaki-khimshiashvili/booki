-- Removes everything seed_paul_saburtalo_demo_bookings.sql created.
-- Deleting the demo auth.users cascades to their profiles, bookings,
-- booking_items and rate-limit rows; the daily stats trigger recomputes the
-- affected days as the bookings go. Real bookings are untouched (matched
-- only by the @seed.booki.invalid email domain).
-- booking_activity_log rows are deleted first, in case its booking_id FK
-- is SET NULL rather than CASCADE and they would otherwise be orphaned.

begin;

delete from public.booking_activity_log
 where booking_id in (
   select b.id from public.bookings b
     join auth.users u on u.id = b.user_id
    where u.email like '%@seed.booki.invalid'
 );

delete from auth.users where email like '%@seed.booki.invalid';

select count(*) as demo_users_left from auth.users where email like '%@seed.booki.invalid';

commit;
