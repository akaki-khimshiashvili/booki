-- Response-time buckets simplified to three: under 1 minute, 1-5 minutes,
-- over 5 minutes. Only the 'buckets' object in the result changes (keys
-- under_1m / m1_5 / over_5m replace the old five); the authorization
-- check, filters and other fields are exactly as before.
create or replace function public.get_booki_response_stats(p_venue_id uuid, p_days integer)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_today date := (now() at time zone 'Asia/Tbilisi')::date;
  v_days integer := least(greatest(p_days, 1), 730);
  v_result jsonb;
begin
  if not exists (
    select 1 from public.venue_staff vs
    where vs.venue_id = p_venue_id
      and vs.user_id = auth.uid()
      and vs.role = 'owner'
  ) then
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
$$;

grant execute on function public.get_booki_response_stats(uuid, integer) to authenticated;
