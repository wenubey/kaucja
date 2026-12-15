-- private.apply_osm_points and private.apply_osm_seed (DATA-01; SC-2; D-11, D-12; Pitfall 8).
-- A re-run on the same load changes nothing, a changed feature is updated in place, a vanished one is
-- soft-hidden and comes back, a broken load never hides the map, user points are never touched and
-- every run is logged. Inside one transaction now() and xmin never change, so outcomes are read from
-- the returned counts and the row state; untouched rows are proved by a backdated updated_at.
-- Two boxes stand in for voivodeships 14 and 12. Everything rolls back.
begin;
select plan(53);

-- Independent of the seed.sql points and of any boundaries, staging rows or runs loaded earlier.
truncate private.voivodeship_parts, private.seed_runs,
         staging.osm_lines, staging.boundary_lines, staging.osm_candidates;
delete from public.points;

insert into private.voivodeship_parts (teryt, geom)
values ('14', extensions.st_makeenvelope(20.0, 51.0, 22.5, 53.5, 4326)),
       ('12', extensions.st_makeenvelope(19.0, 49.2, 21.5, 50.5, 4326));

-- A user-suggested point (Phase 4) in box 14: no OSM key, so no seed run may hide or change it.
insert into public.points
  (name, chain, kind, source, street, house_number, city, postcode, location, voivodeship)
values ('Żabka', 'zabka', 'manual', 'user', 'Nowy Świat', '1', 'Warszawa', '00-497',
        extensions.st_setsrid(extensions.st_makepoint(21.0190, 52.2310), 4326)::extensions.geography,
        '14');
create temporary table user_before on commit drop as
  select to_jsonb(p) as row from public.points p where p.source = 'user';

-- One row per OSM feature, turned into osmium GeoJSONSeq lines by fx_lines.
create temporary table fx (
  label text primary key,
  osm_type text not null,
  osm_id bigint not null,
  geom extensions.geometry not null,
  tags jsonb not null
) on commit drop;

insert into fx (label, osm_type, osm_id, geom, tags)
select v.label, v.osm_type, v.osm_id, extensions.st_geomfromewkt(v.ewkt), v.tags::jsonb
from (values
  ('biedronka', 'node', 2001, 'SRID=4326;POINT(21.0122 52.2297)',
   '{"shop": "supermarket", "brand": "Biedronka", "brand:wikidata": "Q857182", "name": "Biedronka",
     "addr:street": "Marszałkowska", "addr:housenumber": "100", "addr:city": "Warszawa",
     "addr:postcode": "00-001"}'),
  ('lidl_way', 'way', 2002,
   'SRID=4326;POLYGON((19.9400 50.0600, 19.9410 50.0600, 19.9410 50.0606, 19.9400 50.0606,
                       19.9400 50.0600))',
   '{"shop": "supermarket", "brand": "Lidl", "brand:wikidata": "Q151954", "name": "Lidl",
     "building": "retail", "addr:city": "Kraków", "addr:postcode": "30-001"}'),
  ('dino', 'node', 2003, 'SRID=4326;POINT(21.1000 52.3000)',
   '{"shop": "supermarket", "brand": "Dino", "brand:wikidata": "Q11694239", "name": "Dino",
     "addr:street": "Polna", "addr:housenumber": "5", "addr:city": "Marki", "addr:postcode": "05-270"}'),
  ('lidl_berlin', 'node', 2004, 'SRID=4326;POINT(13.4050 52.5200)',
   '{"shop": "supermarket", "brand": "Lidl", "brand:wikidata": "Q151954", "name": "Lidl",
     "addr:city": "Berlin", "addr:postcode": "10115"}'),
  ('netto', 'node', 2005, 'SRID=4326;POINT(21.2000 52.1000)',
   '{"shop": "supermarket", "brand": "Netto", "brand:wikidata": "Q552652", "name": "Netto"}')
) v(label, osm_type, osm_id, ewkt, tags);

create temporary view fx_lines as
select f.label,
       jsonb_build_object(
         'type', 'Feature',
         'geometry', extensions.st_asgeojson(f.geom)::jsonb,
         'properties', f.tags || jsonb_build_object('@type', f.osm_type, '@id', f.osm_id)) as doc
from fx f;

-- Contract (01-10's seed.sh calls apply_osm_seed and reads the run log).
select has_table('private', 'seed_runs', 'private.seed_runs exists');
select results_eq(
  $$ select a.attname::text collate "default", t.typname::text collate "default", a.attnotnull,
            a.attidentity::text, pg_get_expr(d.adbin, d.adrelid) collate "default"
     from pg_attribute a
     join pg_type t on t.oid = a.atttypid
     left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
     where a.attrelid = 'private.seed_runs'::regclass and a.attnum > 0 and not a.attisdropped
     order by a.attnum $$,
  $$ values ('id'::text, 'int8'::text, true, 'a'::text, null::text),
            ('ran_at', 'timestamptz', true, '', 'now()'),
            ('source_timestamp', 'text', false, '', null),
            ('inserted', 'int4', true, '', null),
            ('updated', 'int4', true, '', null),
            ('hidden', 'int4', true, '', null),
            ('restored', 'int4', true, '', null),
            ('skipped_outside', 'int4', true, '', null),
            ('candidates', 'int4', true, '', null) $$,
  'seed_runs has the contract columns in order, an identity id and ran_at defaulting to now()');
select col_is_pk('private', 'seed_runs', 'id', 'seed_runs is keyed by id');
select results_eq(
  $$ select p.proname::text collate "default", pg_get_function_arguments(p.oid),
            pg_get_function_result(p.oid), p.prosecdef,
            coalesce(p.proconfig, '{}') @> array['search_path=""']
     from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'private' and p.proname in ('apply_osm_points', 'apply_osm_seed')
     order by p.proname $$,
  $$ values ('apply_osm_points'::text, 'p_min_ratio numeric DEFAULT 0.8'::text,
             'TABLE(inserted integer, updated integer, hidden integer, restored integer, '
               || 'skipped_outside integer, candidates integer)', true, true),
            ('apply_osm_seed',
             'p_source_timestamp text DEFAULT NULL::text, p_min_ratio numeric DEFAULT 0.8',
             'TABLE(inserted integer, updated integer, hidden integer, restored integer, '
               || 'skipped_outside integer, candidates integer)', true, true) $$,
  'both seed functions have the contract signature, are SECURITY DEFINER and pin search_path=""');

-- The ratio is checked before anything else, so the guard can never be switched off by accident.
select throws_like($$ select * from private.apply_osm_points(null) $$, '%seed_guard%',
                   'a null ratio raises seed_guard');
select throws_like($$ select * from private.apply_osm_points(1.5) $$, '%seed_guard%',
                   'a ratio above 1 raises seed_guard');

-- A first-ever run: nothing active and nothing staged is not a broken load.
select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 0, 0, 0) $$,
                  'no active OSM points and empty staging: all counts are 0 and nothing raises');

-- First run (SC-2): three Polish features and one Lidl in Berlin.
insert into staging.osm_lines (doc)
select l.doc from fx_lines l where l.label in ('biedronka', 'lidl_way', 'dino', 'lidl_berlin');

select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (3, 0, 0, 0, 1, 3) $$,
                  'first run: 3 inserted, 0 updated, 0 hidden, 0 restored, 1 skipped outside, 3 candidates');
select results_eq(
  $$ select p.osm_type::text, p.osm_id, p.chain, p.kind::text, p.source::text, p.voivodeship::text,
            p.removed_at is null
     from public.points p where p.source = 'osm'
     order by p.osm_type, p.osm_id $$,
  $$ values ('n'::text, 2001::bigint, 'biedronka'::text, 'machine'::text, 'osm'::text, '14'::text, true),
            ('n', 2003, 'dino', 'machine', 'osm', '14', true),
            ('w', 2002, 'lidl', 'machine', 'osm', '12', true) $$,
  'the 3 new rows are source osm, visible, with their chain and voivodeship');
select results_eq(
  $$ select p.name, p.street, p.house_number, p.city, p.postcode, extensions.st_astext(p.location)
     from public.points p where p.osm_type = 'n' and p.osm_id = 2003 $$,
  $$ values ('Dino'::text, 'Polna'::text, '5'::text, 'Marki'::text, '05-270'::text,
             'POINT(21.1 52.3)'::text) $$,
  'the Dino row carries its name, address and location from the candidate');
select is_empty($$ select 1 from public.points p where p.osm_id = 2004 $$,
                'the Lidl in Berlin (null voivodeship) is not inserted');
select ok(exists (select 1
                  from public.nearby_points(50.0603, 19.9405, 500, 50) n
                  join public.points p on p.id = n.id
                  where p.osm_type = 'w' and p.osm_id = 2002),
          'nearby_points around the Lidl way returns it while it is visible');

create temporary table ids_first on commit drop as
  select p.osm_type, p.osm_id, p.id from public.points p where p.source = 'osm';
-- Backdated, so a later run that touches a row shows up as updated_at = now().
update public.points set updated_at = '2026-01-01 00:00:00+00' where source = 'osm';

-- Re-run on the same staging (SC-2, D-11).
select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 0, 1, 3) $$,
                  're-run on the same staging: 0 inserted, 0 updated, 0 hidden, 0 restored');
select is((select count(*) from public.points), 4::bigint,
          'the re-run leaves the points count unchanged (3 OSM + 1 user)');
select is_empty($$ select 1 from public.points p
                   where p.source = 'osm' and p.updated_at <> '2026-01-01 00:00:00+00' $$,
                'the re-run writes no row: every updated_at is still backdated');

-- A changed house number updates the row in place.
update staging.osm_lines
set doc = jsonb_set(doc, '{properties,addr:housenumber}', '"5A"')
where doc->'properties'->>'@id' = '2003';

select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 1, 0, 0, 1, 3) $$,
                  'a changed addr:housenumber updates exactly 1 row');
select results_eq(
  $$ select p.id = i.id, p.house_number, p.updated_at = now(), p.removed_at is null
     from public.points p join ids_first i on i.osm_type = p.osm_type and i.osm_id = p.osm_id
     where p.osm_type = 'n' and p.osm_id = 2003 $$,
  $$ values (true, '5A'::text, true, true) $$,
  'the Dino row keeps its id, takes the new house number and bumps updated_at');
select is_empty($$ select 1 from public.points p
                   where p.source = 'osm' and p.osm_id <> 2003
                     and p.updated_at <> '2026-01-01 00:00:00+00' $$,
                'the unchanged rows are not touched by the update run');

-- A moved node (about 0.7 m) counts as a change: location is compared through its bytes.
update staging.osm_lines
set doc = jsonb_set(doc, '{geometry,coordinates}', '[21.01221, 52.2297]')
where doc->'properties'->>'@id' = '2001';

select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 1, 0, 0, 1, 3) $$,
                  'a node moved by 0.00001 degrees updates exactly 1 row');
select results_eq(
  $$ select p.id = i.id, extensions.st_astext(p.location)
     from public.points p join ids_first i on i.osm_type = p.osm_type and i.osm_id = p.osm_id
     where p.osm_type = 'n' and p.osm_id = 2001 $$,
  $$ values (true, 'POINT(21.01221 52.2297)'::text) $$,
  'the Biedronka row keeps its id and takes the new location');

-- Guard (Pitfall 8): 3 active OSM points, broken loads.
create temporary table lines_good on commit drop as select l.doc from staging.osm_lines l;
truncate staging.osm_lines;

select throws_like($$ select * from private.apply_osm_points() $$, '%seed_guard%',
                   'an empty load raises seed_guard');
select is_empty($$ select 1 from public.points p where p.removed_at is not null $$,
                'after the empty-load guard no row is hidden');

insert into staging.osm_lines (doc)
select g.doc from lines_good g where g.doc->'properties'->>'@id' = '2001';
select throws_like($$ select * from private.apply_osm_points() $$, '%seed_guard%',
                   'a load with 1 of the 3 features raises seed_guard (1 < 0.8 x 3)');

-- The Lidl way vanishes from OSM: 2 of 3 Polish candidates.
insert into staging.osm_lines (doc)
select g.doc from lines_good g where g.doc->'properties'->>'@id' in ('2003', '2004');
select throws_like($$ select * from private.apply_osm_points() $$, '%seed_guard%',
                   'with the default ratio 2 of 3 features also raises seed_guard (2 < 2.4)');
select results_eq(
  $$ select count(*) filter (where p.removed_at is not null), count(*) from public.points p $$,
  $$ values (0::bigint, 4::bigint) $$,
  'after every guard failure no row is hidden and no row is gone');

-- Soft-hide (D-12), with the ratio lowered on purpose.
select results_eq($$ select * from private.apply_osm_points(0.6) $$,
                  $$ values (0, 0, 1, 0, 1, 2) $$,
                  'with ratio 0.6 the vanished Lidl way is soft-hidden: hidden 1');
select results_eq(
  $$ select p.id = i.id, p.removed_at = now(), p.updated_at = now()
     from public.points p join ids_first i on i.osm_type = p.osm_type and i.osm_id = p.osm_id
     where p.osm_type = 'w' and p.osm_id = 2002 $$,
  $$ values (true, true, true) $$,
  'the hidden Lidl row still exists with the same id and removed_at set, never deleted');
select ok(not exists (select 1
                      from public.nearby_points(50.0603, 19.9405, 500, 50) n
                      join public.points p on p.id = n.id
                      where p.osm_type = 'w' and p.osm_id = 2002),
          'nearby_points around the Lidl way no longer returns it');
select is((select to_jsonb(p) from public.points p where p.source = 'user'),
          (select u.row from user_before u),
          'the soft-hide run leaves the user point unchanged and visible');
select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 0, 1, 2) $$,
                  'a re-run hides nothing again; hidden rows do not count as active for the guard');

-- OSM re-adds the Lidl way: the same row comes back.
insert into staging.osm_lines (doc)
select g.doc from lines_good g where g.doc->'properties'->>'@id' = '2002';

select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 1, 1, 3) $$,
                  're-adding the Lidl way restores it: restored 1, not inserted or updated');
select results_eq(
  $$ select p.id = i.id, p.removed_at is null
     from public.points p join ids_first i on i.osm_type = p.osm_type and i.osm_id = p.osm_id
     where p.osm_type = 'w' and p.osm_id = 2002 $$,
  $$ values (true, true) $$,
  'the restored Lidl row has its old id and removed_at is null again');
select ok(exists (select 1
                  from public.nearby_points(50.0603, 19.9405, 500, 50) n
                  join public.points p on p.id = n.id
                  where p.osm_type = 'w' and p.osm_id = 2002),
          'nearby_points returns the restored Lidl way again');

-- A feature that moves abroad (null voivodeship) is no longer a Polish candidate: its row is hidden
-- and keeps its last Polish data.
update staging.osm_lines
set doc = jsonb_set(doc, '{geometry,coordinates}', '[13.41, 52.52]')
where doc->'properties'->>'@id' = '2003';

select results_eq($$ select * from private.apply_osm_points(0.6) $$,
                  $$ values (0, 0, 1, 0, 2, 2) $$,
                  'a feature now outside Poland is skipped and its row soft-hidden: hidden 1, skipped 2');
select results_eq(
  $$ select p.removed_at is not null, extensions.st_astext(p.location), p.voivodeship::text
     from public.points p where p.osm_type = 'n' and p.osm_id = 2003 $$,
  $$ values (true, 'POINT(21.1 52.3)'::text, '14'::text) $$,
  'the hidden Dino row keeps its last Polish location and voivodeship');
select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 0, 2, 2) $$,
                  'a re-run while it is still abroad neither restores nor hides it again');

update staging.osm_lines
set doc = jsonb_set(doc, '{geometry,coordinates}', '[21.1, 52.3]')
where doc->'properties'->>'@id' = '2003';
select results_eq($$ select * from private.apply_osm_points() $$,
                  $$ values (0, 0, 0, 1, 1, 3) $$,
                  'back inside Poland, the Dino row is restored');

-- The wrapper: one atomic call. A staged boundary load is rebuilt first; one voivodeship is broken.
insert into staging.osm_lines (doc) select l.doc from fx_lines l where l.label = 'netto';
update staging.osm_lines
set doc = jsonb_set(doc, '{properties,name}', '"Biedronka Centrum"')
where doc->'properties'->>'@id' = '2001';
insert into staging.boundary_lines (doc)
values (jsonb_build_object(
          'type', 'Feature',
          'geometry',
          extensions.st_asgeojson(extensions.st_makeenvelope(20.0, 51.0, 22.5, 53.5, 4326))::jsonb,
          'properties',
          jsonb_build_object('@type', 'relation', '@id', 130935, 'boundary', 'administrative',
                             'admin_level', '4', 'teryt:terc', '14')));

select throws_like($$ select * from private.apply_osm_seed('2026-12-13T21:21:57Z') $$,
                   '%voivodeship_guard%',
                   'apply_osm_seed rebuilds staged boundaries first: 1 voivodeship raises voivodeship_guard');
select results_eq(
  $$ select (select count(*) from staging.osm_lines), (select count(*) from staging.boundary_lines),
            (select count(*) from private.voivodeship_parts), (select count(*) from private.seed_runs),
            (select count(*) from public.points),
            (select count(*) from public.points p where p.name = 'Biedronka Centrum') $$,
  $$ values (5::bigint, 1::bigint, 2::bigint, 0::bigint, 4::bigint, 0::bigint) $$,
  'the failed run leaves staging, voivodeship parts, the run log and the points untouched');

-- A good run with staged lines and no staged boundaries.
delete from staging.boundary_lines;
create temporary table seed_out on commit drop as
  select * from private.apply_osm_seed('2026-12-13T21:21:57Z');

select results_eq($$ select * from seed_out $$,
                  $$ values (1, 1, 0, 0, 1, 4) $$,
                  'apply_osm_seed returns the counts: Netto inserted, renamed Biedronka updated');
select results_eq(
  $$ select r.source_timestamp, r.inserted, r.updated, r.hidden, r.restored, r.skipped_outside,
            r.candidates, r.ran_at = now()
     from private.seed_runs r $$,
  $$ values ('2026-12-13T21:21:57Z'::text, 1, 1, 0, 0, 1, 4, true) $$,
  'exactly one seed_runs row, with the same counts and the OSM replication timestamp');
select results_eq(
  $$ select (select count(*) from staging.osm_lines), (select count(*) from staging.boundary_lines),
            (select count(*) from staging.osm_candidates) $$,
  $$ values (0::bigint, 0::bigint, 0::bigint) $$,
  'apply_osm_seed truncates osm_lines, boundary_lines and osm_candidates');
select is((select count(*) from private.voivodeship_parts), 2::bigint,
          'with no staged boundaries the voivodeship parts are kept');
select results_eq(
  $$ select p.osm_id, p.name from public.points p where p.osm_id in (2001, 2005) order by p.osm_id $$,
  $$ values (2001::bigint, 'Biedronka Centrum'::text), (2005, 'Netto') $$,
  'the seed run wrote the rename and the new Netto point');
select is((select to_jsonb(p) from public.points p where p.source = 'user'),
          (select u.row from user_before u),
          'after every run the user point is still present, unchanged and visible');

-- Server-side only (T-01-09-3).
select ok(not has_function_privilege('anon', 'private.apply_osm_points(numeric)', 'execute'),
          'anon cannot execute apply_osm_points');
select ok(not has_function_privilege('authenticated', 'private.apply_osm_points(numeric)', 'execute'),
          'authenticated cannot execute apply_osm_points');
select ok(not has_function_privilege('anon', 'private.apply_osm_seed(text, numeric)', 'execute'),
          'anon cannot execute apply_osm_seed');
select ok(not has_function_privilege('authenticated', 'private.apply_osm_seed(text, numeric)', 'execute'),
          'authenticated cannot execute apply_osm_seed');
select is(tests.sqlstate_as('anon', 'select * from private.apply_osm_seed()'), '42501',
          'anon calling apply_osm_seed gets 42501');
select is(tests.sqlstate_as('authenticated', 'select * from private.apply_osm_seed()'), '42501',
          'authenticated calling apply_osm_seed gets 42501');
select is(tests.sqlstate_as('anon', 'select * from private.seed_runs'), '42501',
          'anon reading seed_runs gets 42501');
select is(tests.sqlstate_as('authenticated', 'select * from private.seed_runs'), '42501',
          'authenticated reading seed_runs gets 42501');

select * from finish();
rollback;
