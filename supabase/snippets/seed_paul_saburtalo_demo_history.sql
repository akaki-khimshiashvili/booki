-- DEMO HISTORY for Paul Saburtalo -- older months, all in the past.
-- Companion to seed_paul_saburtalo_demo_bookings.sql: run THAT first (it
-- creates the 40 demo diners this one reuses). Run this file once per
-- period, editing the three constants below:
--   July   : c_from = '2026-07-07', c_to = '2026-07-31', c_pct = 20
--   August : c_from = '2026-08-01', c_to = '2026-08-31', c_pct = 25
-- (Paul Saburtalo's venue row was created 2026-07-06, hence July 7.)
-- One period per run on purpose: the booking rate limit (5 / 2 min per
-- diner) stays enabled, and inside one transaction now() never advances, so
-- each run may give a diner at most c_max/40 = 4 bookings.
--
-- Statuses: completed 78% / no_show 10% / cancelled 12%; food on all but
-- cancelled. Fri/Sat are busier. No activity-log rows are written -- the
-- nightly purge_stale_booking_activity_log job deletes anything older than
-- today anyway.
--
-- WARNING: close_booki_months() (cron, 02:05 UTC on the 1st) freezes these
-- months into venue_booki_monthly_stats permanently. cleanup_paul_saburtalo_
-- demo_bookings.sql knows how to undo that, before or after the close.

begin;

do $$
declare
  c_venue constant uuid := 'ce100deb-b97a-49ba-8d16-f8f38d0ff18a'; -- Paul Saburtalo
  c_tz    constant text := 'Asia/Tbilisi';
  c_from  constant date := '2026-07-07';
  c_to    constant date := '2026-07-31';
  c_pct   constant int  := 20;   -- % of table-slots that got a booking
  c_max   constant int  := 160;  -- 40 diners x 4, under the rate limit of 5

  v_slots time[] := array['12:00', '15:30', '19:00']::time[];
  v_user_ids uuid[];
  v_names    text[];
  v_dish_ids uuid[];
  v_dish_names text[];
  v_dish_prices numeric[];
  v_ndishes int;
  v_seat record;
  v_day date;
  v_slot time;
  v_i int; v_j int; v_k int; v_idx int; v_n int := 0;
  v_h bigint; v_h2 bigint;
  v_start timestamptz; v_end timestamptz;
  v_status public.booking_status;
  v_party int;
  v_created timestamptz; v_responded timestamptz;
  v_booking_id uuid;
begin
  select array_agg(u.id order by u.email), array_agg(p.full_name order by u.email)
    into v_user_ids, v_names
    from auth.users u join public.profiles p on p.id = u.id
   where u.email like '%@seed.booki.invalid';
  if coalesce(array_length(v_user_ids, 1), 0) < 40 then
    raise exception 'demo diners missing -- run seed_paul_saburtalo_demo_bookings.sql first';
  end if;

  select array_agg(id order by sort_order, name), array_agg(name order by sort_order, name),
         array_agg(price order by sort_order, name)
    into v_dish_ids, v_dish_names, v_dish_prices
    from public.venue_dishes where venue_id = c_venue and price is not null;
  v_ndishes := coalesce(array_length(v_dish_ids, 1), 0);
  if v_ndishes = 0 then raise exception 'Paul Saburtalo has no priced dishes'; end if;

  -- the diners were created "30 days ago" by the first script; make them
  -- older than the history they now have
  update auth.users set created_at = least(created_at, c_from - 1), updated_at = least(updated_at, c_from - 1)
   where email like '%@seed.booki.invalid';
  update public.profiles set created_at = least(created_at, c_from - 1)
   where id = any (v_user_ids);

  for v_i in 0..(c_to - c_from) loop
    v_day := c_from + v_i;
    foreach v_slot in array v_slots loop
      for v_seat in
        select id, name, capacity_min, capacity_max from public.seats
         where venue_id = c_venue and is_bookable order by name
      loop
        v_h := hashtext(v_day::text || '|' || v_seat.name || '|' || v_slot::text)::bigint & 2147483647;
        continue when v_h % 100 >= c_pct + case when extract(dow from v_day) in (5, 6) then 15 else 0 end;

        v_start := (v_day + v_slot) at time zone c_tz;
        v_end   := v_start + interval '3 hours';

        continue when exists (
          select 1 from public.bookings b
           where b.seat_id = v_seat.id
             and b.status in ('pending', 'confirmed', 'completed')
             and b.start_time < v_end + interval '30 minutes'
             and b.end_time   > v_start - interval '30 minutes'
        );

        if v_n >= c_max then
          raise exception 'hit % bookings before % -- lower c_pct or shorten the period', c_max, c_to;
        end if;

        v_h2 := hashtext('s|' || v_day::text || '|' || v_seat.name || '|' || v_slot::text)::bigint & 2147483647;
        v_status := (case when v_h2 % 100 < 78 then 'completed'
                          when v_h2 % 100 < 88 then 'no_show'
                          else 'cancelled' end)::public.booking_status;

        v_party := v_seat.capacity_min + (v_h % (v_seat.capacity_max - v_seat.capacity_min + 1))::int;
        v_created := v_start - ((24 + v_h % 48) * interval '1 hour');
        v_responded := v_created + ((5 + v_h % 40) * interval '1 minute');
        v_idx := (v_n % array_length(v_user_ids, 1)) + 1;

        insert into public.bookings (
          venue_id, seat_id, user_id, party_size, start_time, end_time,
          status, created_at, responded_at, decline_reason
        ) values (
          c_venue, v_seat.id, v_user_ids[v_idx], v_party, v_start, v_end,
          v_status, v_created, v_responded,
          case when v_status = 'cancelled' then 'other' end
        ) returning id into v_booking_id;

        if v_status <> 'cancelled' then
          v_k := 1 + ((v_h / 7) % 4)::int;
          for v_j in 0..v_k - 1 loop
            v_idx := 1 + (((v_h / 11)::int + 5 * v_j) % v_ndishes);
            insert into public.booking_items (
              booking_id, venue_id, dish_id, dish_name, unit_price, quantity, unavailable, created_at
            ) values (
              v_booking_id, c_venue, v_dish_ids[v_idx], v_dish_names[v_idx],
              v_dish_prices[v_idx], 1 + (((v_h / 13) + v_j) % 3)::int, false, v_created
            );
          end loop;
        end if;

        v_n := v_n + 1;
      end loop;
    end loop;
  end loop;

  raise notice 'demo history % .. %: % bookings', c_from, c_to, v_n;
end $$;

select date_trunc('month', b.start_time at time zone 'Asia/Tbilisi')::date as month,
       b.status, count(*) as bookings, sum(b.party_size) as guests
  from public.bookings b
  join auth.users u on u.id = b.user_id
 where u.email like '%@seed.booki.invalid' and b.start_time < date '2026-09-01'
 group by 1, 2
 order by 1, 2;

commit;
