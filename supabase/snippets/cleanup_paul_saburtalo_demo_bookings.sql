-- Removes everything seed_paul_saburtalo_demo_bookings.sql created.
-- Deleting the demo auth.users cascades to their profiles, bookings,
-- booking_items and rate-limit rows; the daily stats trigger recomputes the
-- affected days as the bookings go. Real bookings are untouched (matched
-- only by the @seed.booki.invalid email domain).
-- booking_activity_log rows are deleted first, in case its booking_id FK
-- is SET NULL rather than CASCADE and they would otherwise be orphaned.

-- MONTH CLOSE: the cron job close_booki_months() (1st of each month, 02:05
-- UTC) freezes every past month's daily stats into venue_booki_monthly_stats,
-- after which refresh_booki_daily_stats refuses to recompute that month --
-- so deleting bookings from a closed month would NOT change its totals.
-- Safe to run before or after a close: Paul Saburtalo's monthly rows are
-- dropped first (so the delete triggers below recompute the daily stats
-- from the real bookings that remain), then any month that is already past
-- is closed again from those corrected numbers.

begin;

delete from public.venue_booki_monthly_stats
 where venue_id = 'ce100deb-b97a-49ba-8d16-f8f38d0ff18a'
   and month_start between date '2026-07-01' and date '2026-09-01';

delete from public.booking_activity_log
 where booking_id in (
   select b.id from public.bookings b
     join auth.users u on u.id = b.user_id
    where u.email like '%@seed.booki.invalid'
 );

delete from auth.users where email like '%@seed.booki.invalid';

-- re-freeze whichever of those months are already over, now with true numbers
select public.close_booki_months('ce100deb-b97a-49ba-8d16-f8f38d0ff18a');

select count(*) as demo_users_left from auth.users where email like '%@seed.booki.invalid';

commit;
