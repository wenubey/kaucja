-- Near-me read RPC (D-14): lean static fields, nearest first, no status data.
-- STABLE so PostgREST also serves it over GET. SECURITY DEFINER with an empty search_path,
-- because it is the only door to the locked points table; every name is schema-qualified.
-- The outputs are latitude/longitude, not lat/lon, so they do not clash with the parameters.
create function public.nearby_points(
  lat double precision,
  lon double precision,
  radius_m integer default 1500,
  max_n integer default 50
)
returns table (
  id bigint,
  name text,
  chain text,
  kind public.point_kind,
  source public.point_source,
  street text,
  house_number text,
  city text,
  postcode text,
  latitude double precision,
  longitude double precision,
  voivodeship char(2),
  distance_m double precision
)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_me extensions.geography;
begin
  -- Fixed message: coordinates never go into errors or logs (privacy).
  if lat is null or lon is null or lat not between -90 and 90 or lon not between -180 and 180 then
    raise exception 'invalid coordinates' using errcode = '22023';
  end if;

  -- Longitude first.
  v_me := extensions.st_setsrid(extensions.st_makepoint(lon, lat), 4326)::extensions.geography;

  -- Hard caps (D-14): radius 1..5000 m, 1..200 rows. Geography distances are metres.
  -- Ordered by distance (column 13), then id, so equal distances come back in a stable order.
  return query
    select p.id, p.name, p.chain, p.kind, p.source, p.street, p.house_number, p.city, p.postcode,
           extensions.st_y(p.location::extensions.geometry),
           extensions.st_x(p.location::extensions.geometry),
           p.voivodeship,
           extensions.st_distance(p.location, v_me)
    from public.points p
    where p.removed_at is null
      and extensions.st_dwithin(p.location, v_me, least(greatest(coalesce(radius_m, 1500), 1), 5000))
    order by 13, p.id
    limit least(greatest(coalesce(max_n, 50), 1), 200);
end
$$;

-- D-18: callable before sign-in by anon and by authenticated; nobody else through PUBLIC.
revoke all on function public.nearby_points(double precision, double precision, integer, integer) from public, anon, authenticated;
grant execute on function public.nearby_points(double precision, double precision, integer, integer) to anon, authenticated;
