-- DEMO DATA for the booki-partner dashboard -- Paul Saburtalo only.
-- Run by hand in the Supabase SQL editor. Deliberately NOT in migrations/.
--
-- Why fake diner accounts and not "manual" (guest_name) bookings:
-- refresh_booki_daily_stats only counts bookings with user_id NOT NULL, so
-- staff/walk-in bookings never reach the dashboard. Each demo diner below is
-- a real auth.users row (no password, unconfirmable @seed.booki.invalid
-- email, so nobody can log in as them) + the profile handle_new_user makes,
-- whose full_name is what shows up as the customer's name.
--
-- What the dashboard counts (from refresh_booki_daily_stats):
--   reservations   = confirmed + completed + no_show
--   visited_guests = party_size of completed
--   income         = SUM(unit_price * quantity) of booking_items on completed
-- pending/cancelled add nothing until staff act on them. Past days become
-- completed / no_show / cancelled history for the charts; upcoming days
-- (today's later slots .. +4 days) are mostly PENDING, each with a food
-- order, so they show up in the staff inbox ready to be accepted or declined
-- (and will trigger staff notifications). Accepting one -> confirmed; it
-- counts as income only once the seat is released and it becomes completed.
--
-- Rate limit (5 requests / 2 min per diner) is left fully enabled: no
-- trigger is disabled, and every demo diner gets at most 4 bookings.
--
-- Everything is undone by cleanup_paul_saburtalo_demo_bookings.sql.
-- Dry run: change the final `commit;` to `rollback;`.

begin;

do $$
declare
  c_venue constant uuid := 'ce100deb-b97a-49ba-8d16-f8f38d0ff18a'; -- Paul Saburtalo
  c_tz    constant text := 'Asia/Tbilisi';
  c_max   constant int  := 160;  -- 40 diners x 4 bookings, well under the rate limit's 5

  v_names text[] := array[
    'Nino Beridze', 'Giorgi Kapanadze', 'Mariam Gelashvili', 'Luka Tsereteli',
    'Ana Meladze', 'Davit Chikovani', 'Tamar Jgenti', 'Saba Lomidze',
    'Nika Abashidze', 'Salome Kvaratskhelia', 'Levan Gogichaishvili', 'Eka Mgaloblishvili',
    'Irakli Dzidziguri', 'Keti Japaridze', 'Gela Bakuradze', 'Nutsa Tabidze',
    'Zurab Kalandadze', 'Lika Sikharulidze', 'Tornike Maisuradze', 'Mzia Chkheidze',
    'Beka Nadiradze', 'Sopo Lortkipanidze', 'Vakho Gvilava', 'Natia Kobakhidze',
    'Otar Shengelia', 'Tinatin Dadiani', 'Mikheil Chanturia', 'Ketevan Papava',
    'Anri Zhorzholiani', 'Elene Kharatishvili', 'Emma Johnson', 'Oliver Smith',
    'Sophie Martin', 'Daniel Cohen', 'Laura Schmidt', 'Marco Rossi',
    'Anna Kowalski', 'James Carter', 'Yuki Tanaka', 'Omar Haddad'
  ];
  v_slots time[] := array['12:00', '15:30', '19:00']::time[]; -- 3h each, 30 min turnover

  v_user_ids    uuid[] := '{}';
  v_dish_ids    uuid[];
  v_dish_names  text[];
  v_dish_prices numeric[];
  v_ndishes     int;

  v_today date := (now() at time zone c_tz)::date;
  v_seat  record;
  v_uid   uuid;
  v_day   date;
  v_slot  time;
  v_i     int;
  v_j     int;
  v_k     int;
  v_idx   int;
  v_n     int := 0;
  v_h     bigint;
  v_h2    bigint;
  v_start timestamptz;
  v_end   timestamptz;
  v_status  public.booking_status;
  v_party   int;
  v_created timestamptz;
  v_responded timestamptz;
  v_booking_id uuid;
  v_name  text;
begin
  if not exists (select 1 from public.venues where id = c_venue) then
    raise exception 'Paul Saburtalo venue not found';
  end if;
  if exists (select 1 from auth.users where email like '%@seed.booki.invalid') then
    raise exception 'demo seed already applied -- run the cleanup script first';
  end if;

  select array_agg(id order by sort_order, name),
         array_agg(name order by sort_order, name),
         array_agg(price order by sort_order, name)
    into v_dish_ids, v_dish_names, v_dish_prices
    from public.venue_dishes
   where venue_id = c_venue and price is not null;
  v_ndishes := coalesce(array_length(v_dish_ids, 1), 0);
  if v_ndishes = 0 then
    raise exception 'Paul Saburtalo has no priced dishes';
  end if;

  -- 40 demo diners -------------------------------------------------------
  for v_i in 1..array_length(v_names, 1) loop
    v_uid := gen_random_uuid();
    insert into auth.users (
      id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change_token_new, email_change
    ) values (
      v_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      format('demo.guest.%s@seed.booki.invalid', lpad(v_i::text, 2, '0')),
      '', now(),
      '{"provider":"email","providers":["email"]}', '{"demo_seed":true}',
      now() - interval '30 days', now() - interval '30 days',
      '', '', '', ''
    );
    -- handle_new_user already inserted the profile row (role 'customer').
    update public.profiles set full_name = v_names[v_i] where id = v_uid;
    v_user_ids := v_user_ids || v_uid;
  end loop;

  -- bookings: 15 days back .. 4 days ahead, every bookable table, 3 slots/day
  for v_i in -14..4 loop
    v_day := v_today + v_i;
    foreach v_slot in array v_slots loop
      for v_seat in
        select id, name, capacity_min, capacity_max
          from public.seats
         where venue_id = c_venue and is_bookable
         order by name
      loop
        continue when v_n >= c_max;

        v_h := hashtext(v_day::text || '|' || v_seat.name || '|' || v_slot::text)::bigint & 2147483647;
        -- ~30% of past slots, ~60% of upcoming ones (more to act on in the UI)
        continue when v_h % 100 >= case when v_i >= 0 then 60 else 30 end;

        v_start := (v_day + v_slot) at time zone c_tz;
        v_end   := v_start + interval '3 hours';

        -- never stack on an existing (real) booking of the same table
        continue when exists (
          select 1 from public.bookings b
           where b.seat_id = v_seat.id
             and b.status in ('pending', 'confirmed', 'completed')
             and b.start_time < v_end + interval '30 minutes'
             and b.end_time   > v_start - interval '30 minutes'
        );

        v_h2 := hashtext('s|' || v_day::text || '|' || v_seat.name || '|' || v_slot::text)::bigint & 2147483647;
        if v_end < now() then
          v_status := (case when v_h2 % 100 < 78 then 'completed'
                            when v_h2 % 100 < 88 then 'no_show'
                            else 'cancelled' end)::public.booking_status;
        else
          -- upcoming: 3 in 4 still waiting for staff, the rest already accepted
          v_status := (case when v_h2 % 100 < 75 then 'pending' else 'confirmed' end)::public.booking_status;
        end if;

        v_party := v_seat.capacity_min + (v_h % (v_seat.capacity_max - v_seat.capacity_min + 1))::int;
        if v_status = 'pending' then
          -- fresh requests, sent within the last few hours; nobody has answered
          v_created := now() - ((10 + v_h % 300) * interval '1 minute');
          v_responded := null;
        else
          v_created := least(v_start - ((24 + v_h % 48) * interval '1 hour'),
                             now() - interval '30 minutes');
          v_responded := least(v_created + ((5 + v_h % 40) * interval '1 minute'),
                               now() - interval '1 minute');
        end if;

        v_idx := (v_n % array_length(v_user_ids, 1)) + 1;
        v_name := v_names[v_idx];

        insert into public.bookings (
          venue_id, seat_id, user_id, party_size, start_time, end_time,
          status, created_at, responded_at, decline_reason
        ) values (
          c_venue, v_seat.id, v_user_ids[v_idx], v_party, v_start, v_end,
          v_status, v_created, v_responded,
          case when v_status = 'cancelled' then 'other' end
        )
        returning id into v_booking_id;

        -- dishes (not for cancelled ones)
        if v_status <> 'cancelled' then
          v_k := 1 + ((v_h / 7) % 4)::int;
          for v_j in 0..v_k - 1 loop
            v_idx := 1 + (((v_h / 11)::int + 5 * v_j) % v_ndishes);
            insert into public.booking_items (
              booking_id, venue_id, dish_id, dish_name, unit_price, quantity,
              unavailable, created_at
            ) values (
              v_booking_id, c_venue, v_dish_ids[v_idx], v_dish_names[v_idx],
              v_dish_prices[v_idx], 1 + (((v_h / 13) + v_j) % 3)::int,
              false, v_created
            );
          end loop;
        end if;

        -- the trigger only logged 'requested'; add what happened next so the
        -- partner activity feed reads like a real day (nothing for pending:
        -- staff's own accept/decline will log that)
        if v_status = 'pending' then
          null;
        elsif v_status = 'cancelled' then
          insert into public.booking_activity_log (
            booking_id, venue_id, seat_id, seat_name, customer_name,
            party_size, event_type, occurred_at, start_time
          ) values (v_booking_id, c_venue, v_seat.id, v_seat.name, v_name,
                    v_party, 'cancelled', v_responded, v_start);
        else
          insert into public.booking_activity_log (
            booking_id, venue_id, seat_id, seat_name, customer_name,
            party_size, event_type, occurred_at, start_time
          ) values (v_booking_id, c_venue, v_seat.id, v_seat.name, v_name,
                    v_party, 'confirmed', v_responded, v_start);
          if v_status in ('completed', 'no_show') then
            insert into public.booking_activity_log (
              booking_id, venue_id, seat_id, seat_name, customer_name,
              party_size, event_type, occurred_at, start_time
            ) values (v_booking_id, c_venue, v_seat.id, v_seat.name, v_name,
                      v_party, v_status::text, v_end, v_start);
          end if;
        end if;

        v_n := v_n + 1;
      end loop;
    end loop;
  end loop;

  raise notice 'demo seed: % diners, % bookings', array_length(v_user_ids, 1), v_n;
end $$;

-- What was created, by status
select b.status, count(*) as bookings, sum(b.party_size) as guests
  from public.bookings b
  join auth.users u on u.id = b.user_id
 where u.email like '%@seed.booki.invalid'
 group by b.status
 order by b.status;

-- What the dashboard will now show (last 20 days)
select stat_date, reservations, visited_guests, income
  from public.venue_booki_daily_stats
 where venue_id = 'ce100deb-b97a-49ba-8d16-f8f38d0ff18a'
 order by stat_date desc
 limit 20;

commit;
