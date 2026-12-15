-- private.voivodeship_for and private.rebuild_voivodeships (D-09, D-10, Pitfall 5).
-- Synthetic boxes stand in for the admin_level=4 relations, so the expected TERYT code of every
-- probe point is known exactly. Everything rolls back at the end.
begin;
select plan(30);

-- Independent of any boundaries loaded earlier.
truncate private.voivodeship_parts, staging.boundary_lines;

-- osmium GeoJSONSeq shape (export with -a type,id). Box 14 is densified to ~1000 vertices, so
-- st_subdivide has to split it. The last three rows must be ignored: no teryt:terc (Brandenburg),
-- boundary=political (over Berlin) and admin_level=6 (over Prague).
insert into staging.boundary_lines (doc)
select jsonb_build_object(
         'type', 'Feature',
         'geometry', extensions.st_asgeojson(extensions.st_multi(
                       case when f.dense
                            then extensions.st_segmentize(
                                   extensions.st_makeenvelope(f.xmin, f.ymin, f.xmax, f.ymax, 4326), 0.01)
                            else extensions.st_makeenvelope(f.xmin, f.ymin, f.xmax, f.ymax, 4326)
                       end))::jsonb,
         'properties', jsonb_strip_nulls(jsonb_build_object(
                         '@type', f.osm_type, '@id', f.osm_id, 'boundary', f.boundary,
                         'admin_level', f.admin_level, 'teryt:terc', f.teryt, 'name', f.name)))
from (
  values
    ('relation', 130935, 'administrative', '4', '14', 'województwo mazowieckie',
     20.0::float8, 51.0::float8, 22.5::float8, 53.5::float8, true),
    ('relation', 224459, 'administrative', '4', '12', 'województwo małopolskie', 19.0, 49.2, 21.5, 50.5, false),
    ('relation', 130975, 'administrative', '4', '22', 'województwo pomorskie', 16.7, 53.6, 19.7, 54.9, false),
    ('relation', 62504, 'administrative', '4', null, 'Brandenburg', 12.0, 51.5, 14.7, 53.5, false),
    ('relation', 900001, 'political', '4', '14', 'Berlin (political)', 13.0, 52.3, 13.8, 52.7, false),
    ('relation', 900002, 'administrative', '6', '14', 'powiat (level 6)', 14.2, 49.9, 14.7, 50.2, false)
  union all
  -- The other 13 voivodeships as 0.1 degree boxes far away. Code 32 uses osmium's short type 'r'.
  select case when v.teryt = '32' then 'r' else 'relation' end, 900100 + v.teryt::int,
         'administrative', '4', v.teryt::text, 'województwo ' || v.name,
         0.0, -60.0 + v.i, 0.1, -59.9 + v.i, false
  from (select vv.teryt, vv.name, row_number() over (order by vv.teryt) as i
        from public.voivodeships vv where vv.teryt not in ('12', '14', '22')) v
) f(osm_type, osm_id, boundary, admin_level, teryt, name, xmin, ymin, xmax, ymax, dense);

-- Probe points, longitude first. Offsets are geodesic metres due west of box 14's west edge.
create temporary table probes (label text primary key, geom extensions.geometry not null) on commit drop;
insert into probes (label, geom)
select p.label, extensions.st_setsrid(extensions.st_makepoint(p.lon, p.lat), 4326)
from (values ('warszawa', 21.0122, 52.2297),
             ('krakow', 19.9450, 50.0647),
             ('gdansk', 18.6466, 54.3520),
             ('edge-14', 20.0, 52.0),
             ('berlin', 13.4050, 52.5200),
             ('praha', 14.4378, 50.0755)) p(label, lon, lat);
insert into probes (label, geom)
select o.label,
       extensions.st_project(extensions.st_setsrid(extensions.st_makepoint(20.0, 52.0), 4326)
                             ::extensions.geography, o.metres, radians(270))::extensions.geometry
from (values ('west-300', 300), ('west-1500', 1500)) o(label, metres);

-- Schema contract.
select has_table('staging', 'boundary_lines', 'staging.boundary_lines exists');
select has_table('private', 'voivodeship_parts', 'private.voivodeship_parts exists');
select is(pg_get_indexdef(to_regclass('private.voivodeship_parts_gix')),
          'CREATE INDEX voivodeship_parts_gix ON private.voivodeship_parts USING gist (geom)',
          'voivodeship_parts has the GiST index voivodeship_parts_gix on geom');
select is_empty($$ select p.oid::regprocedure::text
                   from pg_proc p
                   join pg_namespace n on n.oid = p.pronamespace
                   where n.nspname = 'private'
                     and p.proname in ('voivodeship_for', 'rebuild_voivodeships')
                     and not coalesce(p.proconfig, '{}') @> array['search_path=""'] $$,
                'both voivodeship functions pin search_path=""');

-- Load: only administrative admin_level=4 relations with a known TERYT code.
select is(private.rebuild_voivodeships(), 16, 'rebuild_voivodeships returns 16 TERYT codes');
select is((select count(distinct vp.teryt) from private.voivodeship_parts vp), 16::bigint,
          'voivodeship_parts holds 16 distinct TERYT codes after the rebuild');
select ok((select count(*) > 1 and max(extensions.st_npoints(vp.geom)) <= 255
           from private.voivodeship_parts vp where vp.teryt = '14'),
          'the densified box 14 is stored as several polygons of at most 255 vertices');

-- Strict containment (D-09).
select is(private.voivodeship_for((select geom from probes where label = 'warszawa')), '14',
          'Warszawa is in 14 mazowieckie');
select is(private.voivodeship_for((select geom from probes where label = 'krakow')), '12',
          'Kraków is in 12 małopolskie');
select is(private.voivodeship_for((select geom from probes where label = 'gdansk')), '22',
          'Gdańsk is in 22 pomorskie');
select is(private.voivodeship_for((select geom from probes where label = 'edge-14')), '14',
          'a point exactly on the west edge of box 14 counts as inside');

-- Foreign shops from the Geofabrik buffer stay foreign (Pitfall 5).
select is(private.voivodeship_for((select geom from probes where label = 'berlin')), null,
          'Berlin gets no voivodeship (Brandenburg has no teryt:terc, the political relation is ignored)');
select is(private.voivodeship_for((select geom from probes where label = 'berlin'), '05-123'), null,
          'Berlin with a Polish-format postcode is still null (far more than 1 km away)');
select is(private.voivodeship_for((select geom from probes where label = 'praha')), null,
          'an admin_level=6 relation with a TERYT-like code is ignored');

-- The 1 km fallback only for Polish-format postcodes (NN-NNN).
select is(private.voivodeship_for((select geom from probes where label = 'west-300'), '05-123'), '14',
          '300 m outside box 14 with postcode 05-123 takes the nearest voivodeship');
select is(private.voivodeship_for((select geom from probes where label = 'west-300'), '10115'), null,
          '300 m outside box 14 with a German postcode stays null');
select is(private.voivodeship_for((select geom from probes where label = 'west-300')), null,
          '300 m outside box 14 without a postcode stays null');
select is(private.voivodeship_for((select geom from probes where label = 'west-300'), '05-1234'), null,
          'the postcode pattern is anchored: 05-1234 does not count as Polish');
select is(private.voivodeship_for((select geom from probes where label = 'west-1500'), '05-123'), null,
          '1500 m outside box 14 is beyond the 1 km fallback');

-- Guard: a broken load (here the administrative 14 relation is missing) raises and keeps the old
-- parts. The political relation with teryt:terc 14 must not make up for it.
delete from staging.boundary_lines
where doc->'properties'->>'teryt:terc' = '14' and doc->'properties'->>'boundary' = 'administrative'
  and doc->'properties'->>'admin_level' = '4';
select throws_like($$ select private.rebuild_voivodeships() $$, '%voivodeship_guard%',
                   'rebuild with 15 TERYT codes raises voivodeship_guard');
select is((select count(distinct vp.teryt) from private.voivodeship_parts vp), 16::bigint,
          'after the guard fires voivodeship_parts still holds 16 distinct TERYT codes');
select is(private.voivodeship_for((select geom from probes where label = 'warszawa')), '14',
          'after the guard fires Warszawa is still in 14');

-- Neither function is reachable by client roles (T-01-06-2).
select ok(not has_function_privilege('anon', 'private.voivodeship_for(extensions.geometry, text)', 'execute'),
          'anon cannot execute voivodeship_for');
select ok(not has_function_privilege('authenticated', 'private.voivodeship_for(extensions.geometry, text)', 'execute'),
          'authenticated cannot execute voivodeship_for');
select ok(not has_function_privilege('anon', 'private.rebuild_voivodeships()', 'execute'),
          'anon cannot execute rebuild_voivodeships');
select ok(not has_function_privilege('authenticated', 'private.rebuild_voivodeships()', 'execute'),
          'authenticated cannot execute rebuild_voivodeships');
select is(tests.sqlstate_as('anon', 'select private.rebuild_voivodeships()'), '42501',
          'anon calling rebuild_voivodeships gets 42501');
select is(tests.sqlstate_as('authenticated', 'select private.rebuild_voivodeships()'), '42501',
          'authenticated calling rebuild_voivodeships gets 42501');
select is(tests.sqlstate_as('anon', $q$select private.voivodeship_for(
            extensions.st_setsrid(extensions.st_makepoint(21.0122, 52.2297), 4326), '05-123')$q$), '42501',
          'anon calling voivodeship_for gets 42501');
select is(tests.sqlstate_as('authenticated', $q$select private.voivodeship_for(
            extensions.st_setsrid(extensions.st_makepoint(21.0122, 52.2297), 4326), '05-123')$q$), '42501',
          'authenticated calling voivodeship_for gets 42501');

select * from finish();
rollback;
