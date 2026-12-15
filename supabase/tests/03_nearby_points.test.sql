-- public.nearby_points: the near-me read RPC (D-12, D-14, D-18).
-- Each fixture group has its own base coordinate at least 40 km from the others,
-- so every assertion sees only its own rows.
begin;
select plan(19);

-- Isolate from the supabase/seed.sql rows (Pitfall 4); everything rolls back at the end.
delete from public.points;

-- Group A, Warszawa (52.2297, 21.0122): metre fixtures due east, built longitude first.
insert into public.points (name, chain, kind, source, city, location, voivodeship)
select v.name, 'biedronka', 'machine', 'user', 'Warszawa',
       extensions.st_project(extensions.st_setsrid(extensions.st_makepoint(21.0122, 52.2297), 4326)
                             ::extensions.geography, v.metres, radians(90)),
       '14'
from (values ('inside-150', 150), ('outside-250', 250), ('inside-50', 50)) v(name, metres);

-- Group B (52.60, 21.0122), about 41 km north: radius cap fixtures.
insert into public.points (name, chain, source, city, location, voivodeship)
select v.name, 'biedronka', 'user', 'Warszawa',
       extensions.st_project(extensions.st_setsrid(extensions.st_makepoint(21.0122, 52.60), 4326)
                             ::extensions.geography, v.metres, radians(90)),
       '14'
from (values ('cap-4900', 4900), ('cap-6000', 6000)) v(name, metres);

-- Group C (51.80, 21.0122), about 48 km south: 205 points within 1 km for the max_n cap.
insert into public.points (name, chain, source, city, location, voivodeship)
select 'many-' || g, 'biedronka', 'user', 'Warszawa',
       extensions.st_project(extensions.st_setsrid(extensions.st_makepoint(21.0122, 51.80), 4326)
                             ::extensions.geography, g * 4, radians(90)),
       '14'
from generate_series(1, 205) g;

-- Group D (52.2297, 22.00), about 67 km east: one visible and one soft-hidden point.
insert into public.points (name, chain, source, city, location, voivodeship, removed_at)
select v.name, 'biedronka', 'user', 'Warszawa',
       extensions.st_project(extensions.st_setsrid(extensions.st_makepoint(22.00, 52.2297), 4326)
                             ::extensions.geography, v.metres, radians(90)),
       '14', v.removed_at
from (values ('visible', 20, null::timestamptz), ('removed', 10, now())) v(name, metres, removed_at);

-- Group E (52.2297, 20.00), about 69 km west: two points on the same spot, the higher id first.
insert into public.points (id, name, chain, source, city, location, voivodeship)
overriding system value
select v.id, v.name, 'biedronka', 'user', 'Warszawa',
       extensions.st_setsrid(extensions.st_makepoint(20.00, 52.2297), 4326)::extensions.geography, '14'
from (values (1000000002::bigint, 'same-b'), (1000000001::bigint, 'same-a')) v(id, name);

select is((select array_agg(a.name order by a.ord)
           from pg_proc p,
                unnest(p.proargnames, p.proargmodes) with ordinality a(name, mode, ord)
           where p.oid = to_regprocedure('public.nearby_points(double precision, double precision, integer, integer)')
             and a.mode = 't'),
          array['id', 'name', 'chain', 'kind', 'source', 'street', 'house_number', 'city', 'postcode',
                'latitude', 'longitude', 'voivodeship', 'distance_m'],
          'nearby_points returns the D-14 columns in contract order');

-- The radius is geography metres: 50 m and 150 m in, 250 m out, nearest first.
select results_eq($$ select n.name from public.nearby_points(52.2297, 21.0122, 200, 10) n $$,
                  array['inside-50', 'inside-150'],
                  'radius 200 returns the 50 m and 150 m points, nearest first, and not the 250 m one');
select ok((select abs(n.distance_m - 150) < 1
           from public.nearby_points(52.2297, 21.0122, 200, 10) n where n.name = 'inside-150'),
          'distance_m is in metres');
select ok((select n.chain = 'biedronka' and n.kind = 'machine' and n.voivodeship = '14'
                  and n.city = 'Warszawa'
                  and abs(n.latitude - extensions.st_y(p.location::extensions.geometry)) < 1e-6
                  and abs(n.longitude - extensions.st_x(p.location::extensions.geometry)) < 1e-6
           from public.nearby_points(52.2297, 21.0122, 200, 10) n
           join public.points p on p.id = n.id
           where n.name = 'inside-150'),
          'a row carries its chain, kind, voivodeship, city and its own latitude and longitude');
select is_empty($$ select 1 from public.nearby_points(21.0122, 52.2297, 200, 10) $$,
                'swapped lat and lon find nothing (axis-order guard)');

-- Input validation (ASVS V5): fixed message, never the coordinates.
select throws_ok($$ select * from public.nearby_points(95, 21.0122, 200, 10) $$,
                 '22023', 'invalid coordinates', 'lat 95 is rejected');
select throws_ok($$ select * from public.nearby_points(52.2297, 200, 200, 10) $$,
                 '22023', 'invalid coordinates', 'lon 200 is rejected');
select throws_ok($$ select * from public.nearby_points(null, 21.0122, 200, 10) $$,
                 '22023', 'invalid coordinates', 'a null lat is rejected');

select is((select count(*) from public.nearby_points(52.2297, 21.0122)), 3::bigint,
          'the two-argument call uses the defaults (1500 m, 50 rows)');

-- Caps (D-14): radius clamped to 5000 m, max_n clamped to 1..200.
select ok(exists (select 1 from public.nearby_points(52.60, 21.0122, 10000, 10) n where n.name = 'cap-4900'),
          'with radius_m 10000 a point at 4900 m is returned');
select ok(not exists (select 1 from public.nearby_points(52.60, 21.0122, 10000, 10) n where n.name = 'cap-6000'),
          'with radius_m 10000 a point at 6000 m is not returned (radius clamped to 5000 m)');
select is((select count(*) from public.nearby_points(51.80, 21.0122, 1000, 500)), 200::bigint,
          'max_n 500 returns at most 200 rows');
select is((select count(*) from public.nearby_points(51.80, 21.0122, 1000, 0)), 1::bigint,
          'max_n 0 is clamped up to 1 row');

-- D-12: soft-hidden rows never come back.
select results_eq($$ select n.name from public.nearby_points(52.2297, 22.00, 1000, 10) n $$,
                  array['visible'], 'a row with removed_at set is never returned');

select results_eq($$ select n.name from public.nearby_points(52.2297, 20.00, 10, 10) n $$,
                  array['same-a', 'same-b'], 'points at the same distance come back ordered by id');

-- STABLE so PostgREST serves it over GET; definer so it can read the locked table.
select volatility_is('public', 'nearby_points',
                     array['double precision', 'double precision', 'integer', 'integer'], 'stable',
                     'nearby_points is STABLE');
select is_definer('public', 'nearby_points',
                  array['double precision', 'double precision', 'integer', 'integer'],
                  'nearby_points is SECURITY DEFINER');

-- D-18: both client roles may call it.
select is(tests.count_as('anon', 'select * from public.nearby_points(52.2297, 21.0122, 200, 10)'),
          2::bigint, 'anon can call nearby_points');
select is(tests.count_as('authenticated', 'select * from public.nearby_points(52.2297, 21.0122, 200, 10)'),
          2::bigint, 'authenticated can call nearby_points');

select * from finish();
rollback;
