-- Platform admins (booki-admin) can now read each venue's Booki dashboard
-- data, and the team list stops leaking to non-owners.
--
-- 1. The read-only Booki stats / reviews / staff-invite functions only let
--    a venue's *owner* through (a venue_staff row with role = 'owner'). An
--    admin isn't a member of any venue, so the admin panel got "not
--    authorized for this venue". Each of these now also accepts
--    is_admin(); the function bodies are otherwise unchanged. The mutating
--    staff functions (remove / change role / cancel invite) are NOT touched.
-- 2. get_venue_staff let ANY member of the venue list the whole team
--    (names, usernames, roles), which contradicted the owner-only Staff
--    tab. It is now owner or admin only.
-- 3. Admins can read the today's-activity log and closed dates, which
--    previously only venue staff could.

CREATE OR REPLACE FUNCTION public.get_booki_busiest_times(p_venue_id uuid, p_days integer)
 RETURNS TABLE(weekday_index integer, hour_of_day integer, reservation_count integer, guest_count integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    ((extract(dow from (b.start_time at time zone 'Asia/Tbilisi'))::integer + 6) % 7),
    extract(hour from (b.start_time at time zone 'Asia/Tbilisi'))::integer,
    count(*)::integer,
    coalesce(sum(b.party_size), 0)::integer
  from public.bookings b
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and b.status in ('confirmed', 'completed', 'no_show')
    and (b.start_time at time zone 'Asia/Tbilisi')::date > v_today - v_days
    and (b.start_time at time zone 'Asia/Tbilisi')::date <= v_today
  group by 1, 2
  order by 1, 2;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_guest_insights(p_venue_id uuid, p_days integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_from date := (now() at time zone 'Asia/Tbilisi')::date - least(greatest(p_days, 1), 730);
  v_result jsonb;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  with res as (
    select b.user_id as guest_id,
           (b.start_time at time zone 'Asia/Tbilisi')::date as visit_day
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.status in ('confirmed', 'completed', 'no_show')
  ),
  in_period as (
    select distinct r.guest_id
    from res r
    where r.visit_day > v_from and r.visit_day <= v_today
  ),
  returning_guests as (
    select ip.guest_id
    from in_period ip
    where exists (
      select 1 from res r where r.guest_id = ip.guest_id and r.visit_day <= v_from
    )
  ),
  top_guests as (
    select ip.guest_id,
           count(*) as visits,
           max(r.visit_day) as last_visit
    from in_period ip
    join res r on r.guest_id = ip.guest_id and r.visit_day <= v_today
    group by ip.guest_id
    having count(*) >= 2
    order by count(*) desc, max(r.visit_day) desc
    limit 5
  )
  select jsonb_build_object(
    'total', (select count(*) from in_period),
    'returning', (select count(*) from returning_guests),
    'top', coalesce(
      (select jsonb_agg(
         jsonb_build_object(
           'name', nullif(btrim(p.full_name), ''),
           'visits', t.visits,
           'last_visit', t.last_visit
         ) order by t.visits desc, t.last_visit desc)
       from top_guests t
       left join public.profiles p on p.id = t.guest_id),
      '[]'::jsonb)
  ) into v_result;

  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_month_statement(p_venue_id uuid, p_month_start date)
 RETURNS TABLE(stat_date date, reservations integer, visited_guests integer, income numeric, is_closed boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_month date := date_trunc('month', p_month_start::timestamp)::date;
  v_last date;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  if v_month > date_trunc('month', v_today::timestamp)::date then
    raise exception 'month is in the future';
  end if;
  if v_month < date '2020-01-01' then
    raise exception 'month is out of range';
  end if;

  v_last := least(((v_month + interval '1 month')::date - 1), v_today);

  return query
  select
    v_month + g.n,
    coalesce(s.reservations, 0),
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric,
    exists (
      select 1 from public.venue_booki_monthly_stats ms
      where ms.venue_id = p_venue_id and ms.month_start = v_month
    )
  from generate_series(0, v_last - v_month) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = v_month + g.n
  order by g.n;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_response_stats(p_venue_id uuid, p_days integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
  v_result jsonb;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  with answered as (
    select greatest(extract(epoch from (b.responded_at - b.created_at)), 0) as secs
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.responded_at is not null
      and b.responded_by is not null
      and coalesce(b.decline_reason, '') <> 'seat_conflict'
      and (b.created_at at time zone 'Asia/Tbilisi')::date > v_today - v_days
  ),
  waiting as (
    select count(*) as n,
           max(extract(epoch from (now() - b.created_at))) as oldest
    from public.bookings b
    where b.venue_id = p_venue_id
      and b.user_id is not null
      and b.status = 'pending'
      and b.end_time > now()
  )
  select jsonb_build_object(
    'answered', (select count(*) from answered),
    'avg_seconds', (select avg(secs) from answered),
    'median_seconds', (select percentile_cont(0.5) within group (order by secs) from answered),
    'buckets', jsonb_build_object(
      'under_1m', (select count(*) filter (where secs < 60) from answered),
      'm1_5', (select count(*) filter (where secs >= 60 and secs < 300) from answered),
      'over_5m', (select count(*) filter (where secs >= 300) from answered)
    ),
    'pending_count', (select n from waiting),
    'oldest_pending_seconds', (select oldest from waiting)
  ) into v_result;

  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_stats_log(p_venue_id uuid, p_granularity text, p_limit integer, p_offset integer)
 RETURNS TABLE(period_start date, reservations integer, visited_guests integer, income numeric, in_progress boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_cutoff date := public.booki_month_close_cutoff();
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  if p_granularity not in ('day', 'week', 'month') then
    raise exception 'invalid granularity';
  end if;

  if p_granularity = 'month' then
    return query
    select
      m.month_start,
      m.res,
      m.vis,
      m.inc,
      m.month_start >= v_cutoff
    from (
      select ms.month_start as month_start,
             ms.reservations as res,
             ms.visited_guests as vis,
             ms.income as inc
      from public.venue_booki_monthly_stats ms
      where ms.venue_id = p_venue_id
      union all
      select date_trunc('month', s.stat_date::timestamp)::date,
             sum(s.reservations)::integer,
             sum(s.visited_guests)::integer,
             sum(s.income)::numeric
      from public.venue_booki_daily_stats s
      where s.venue_id = p_venue_id
        and not exists (
          select 1 from public.venue_booki_monthly_stats ms2
          where ms2.venue_id = p_venue_id
            and ms2.month_start = date_trunc('month', s.stat_date::timestamp)::date
        )
      group by 1
    ) m
    order by m.month_start desc
    limit least(greatest(p_limit, 1), 100)
    offset greatest(p_offset, 0);
    return;
  end if;

  return query
  select
    d.period,
    d.res,
    d.vis,
    d.inc,
    d.period = date_trunc(p_granularity, v_today::timestamp)::date
  from (
    select date_trunc(p_granularity, s.stat_date::timestamp)::date as period,
           sum(s.reservations)::integer as res,
           sum(s.visited_guests)::integer as vis,
           sum(s.income)::numeric as inc
    from public.venue_booki_daily_stats s
    where s.venue_id = p_venue_id
    group by 1
  ) d
  order by d.period desc
  limit least(greatest(p_limit, 1), 100)
  offset greatest(p_offset, 0);
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_stats_recent_months(p_venue_id uuid)
 RETURNS TABLE(month_start date, stat_date date, reservations integer, visited_guests integer, income numeric, in_progress boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_this_month date := date_trunc('month', v_today::timestamp)::date;
  v_cutoff date := public.booki_month_close_cutoff();
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    m.first_day,
    m.first_day + g.n,
    coalesce(s.reservations, 0),
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric,
    m.first_day >= v_cutoff
  from (
    select (v_this_month - make_interval(months => k))::date as first_day
    from generate_series(0, 3) as k
  ) m
  cross join lateral generate_series(
    0, ((m.first_day + interval '1 month')::date - m.first_day) - 1
  ) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = m.first_day + g.n
  order by m.first_day, g.n;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_stats_series(p_venue_id uuid, p_days integer)
 RETURNS TABLE(stat_date date, visited_guests integer, income numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 90);
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    v_today - g.n,
    coalesce(s.visited_guests, 0),
    coalesce(s.income, 0)::numeric
  from generate_series(0, v_days - 1) as g(n)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date = v_today - g.n
  order by g.n desc;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_stats_summary(p_venue_id uuid)
 RETURNS TABLE(period_key text, reservations integer, visited_guests integer, income numeric, prev_reservations integer, prev_visited_guests integer, prev_income numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    w.period,
    coalesce(sum(s.reservations) filter (where s.stat_date > v_today - w.span), 0)::integer,
    coalesce(sum(s.visited_guests) filter (where s.stat_date > v_today - w.span), 0)::integer,
    coalesce(sum(s.income) filter (where s.stat_date > v_today - w.span), 0)::numeric,
    coalesce(sum(s.reservations) filter (where s.stat_date <= v_today - w.span), 0)::integer,
    coalesce(sum(s.visited_guests) filter (where s.stat_date <= v_today - w.span), 0)::integer,
    coalesce(sum(s.income) filter (where s.stat_date <= v_today - w.span), 0)::numeric
  from (values ('day', 1), ('week', 7), ('two_weeks', 14), ('month', 30))
       as w(period, span)
  left join public.venue_booki_daily_stats s
    on s.venue_id = p_venue_id
   and s.stat_date > v_today - 2 * w.span
   and s.stat_date <= v_today
  group by w.period, w.span
  union all
  select
    'all'::text,
    coalesce(sum(a.reservations), 0)::integer,
    coalesce(sum(a.visited_guests), 0)::integer,
    coalesce(sum(a.income), 0)::numeric,
    0,
    0,
    0::numeric
  from public.venue_booki_daily_stats a
  where a.venue_id = p_venue_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_booki_top_dishes(p_venue_id uuid, p_days integer, p_limit integer)
 RETURNS TABLE(dish_label text, total_quantity integer, order_count integer, order_value numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
  select
    bi.dish_name,
    sum(bi.quantity)::integer,
    count(distinct bi.booking_id)::integer,
    sum(coalesce(bi.unit_price, 0) * bi.quantity)::numeric
  from public.booking_items bi
  join public.bookings b on b.id = bi.booking_id
  where b.venue_id = p_venue_id
    and b.user_id is not null
    and b.status in ('confirmed', 'completed')
    and not bi.unavailable
    and (b.start_time at time zone 'Asia/Tbilisi')::date > v_today - v_days
  group by bi.dish_name
  order by 2 desc, 3 desc, 1
  limit least(greatest(p_limit, 1), 50);
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_venue_reviews(p_venue_id uuid, p_kind text, p_limit integer, p_offset integer)
 RETURNS TABLE(review_id uuid, stars integer, review_text text, reviewed_at timestamp with time zone, reviewer_name text, anonymous boolean, review_kind text, visit_date date)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
           case when r.is_anonymous then null else nullif(btrim(p.full_name), '') end as reviewer,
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

CREATE OR REPLACE FUNCTION public.get_venue_reviews_summary(p_venue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_result jsonb;
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  with rv as (
    select r.rating as stars,
           case when r.booking_id is null then 'other'
                when b.status = 'completed' then 'visit'
                else 'booking' end as kind
    from public.ratings r
    left join public.bookings b on b.id = r.booking_id
    where r.venue_id = p_venue_id
      and not r.is_hidden
  )
  select jsonb_build_object(
    'total', (select count(*) from rv),
    'average', (select round(avg(stars)::numeric, 2) from rv),
    'distribution', jsonb_build_object(
      '1', (select count(*) from rv where stars = 1),
      '2', (select count(*) from rv where stars = 2),
      '3', (select count(*) from rv where stars = 3),
      '4', (select count(*) from rv where stars = 4),
      '5', (select count(*) from rv where stars = 5)
    ),
    'kinds', jsonb_build_object(
      'visit', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'visit'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'visit')),
      'booking', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'booking'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'booking')),
      'other', jsonb_build_object(
        'count', (select count(*) from rv where kind = 'other'),
        'average', (select round(avg(stars)::numeric, 2) from rv where kind = 'other'))
    )
  ) into v_result;

  return v_result;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_venue_staff(p_venue_id uuid)
 RETURNS TABLE(user_id uuid, role text, full_name text, username text, email text, phone text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
    select vs.user_id, vs.role, p.full_name, p.username, u.email::text, p.phone, vs.created_at
    from public.venue_staff vs
    left join public.profiles p on p.id = vs.user_id
    left join auth.users u on u.id = vs.user_id
    where vs.venue_id = p_venue_id
    order by vs.role, vs.created_at;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_venue_staff_invites(p_venue_id uuid)
 RETURNS TABLE(id uuid, email text, role text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not (public.is_admin() or exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id and vs.user_id = auth.uid() and vs.role = 'owner'
  )) then
    raise exception 'not authorized for this venue';
  end if;

  return query
    select vsi.id, vsi.email, vsi.role, vsi.created_at
    from public.venue_staff_invites vsi
    where vsi.venue_id = p_venue_id and vsi.status = 'pending'
    order by vsi.created_at desc;
end;
$function$;

create policy "Admins can view the booking activity log"
  on public.booking_activity_log for select
  using (public.is_admin());

create policy "Admins can view closed dates"
  on public.venue_closed_dates for select
  using (public.is_admin());
