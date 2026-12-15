-- private.build_osm_candidates (DATA-01; D-07, D-08, D-23, D-24; Pitfalls 5 and 7).
-- A tiny osmium GeoJSONSeq fixture stands in for the Poland extract, so every candidate rule has a
-- passing and a failing case. Two boxes stand in for voivodeships 14 and 12. Everything rolls back.
begin;
select plan(47);

-- Independent of any boundaries or staging rows loaded earlier.
truncate private.voivodeship_parts, staging.osm_lines, staging.osm_candidates;

insert into private.voivodeship_parts (teryt, geom)
values ('14', extensions.st_makeenvelope(20.0, 51.0, 22.5, 53.5, 4326)),
       ('12', extensions.st_makeenvelope(19.0, 49.2, 21.5, 50.5, 4326));

-- One row per OSM feature: @type and @id as osmium writes them (-a type,id), the geometry and the
-- tags. F1 (Warszawa) is the anchor for the proximity cases.
create temporary table fx (
  label text primary key,
  osm_type text not null,
  osm_id jsonb not null,
  geom extensions.geometry not null,
  tags jsonb not null
) on commit drop;

insert into fx (label, osm_type, osm_id, geom, tags)
select v.label, v.osm_type, v.osm_id::jsonb, extensions.st_geomfromewkt(v.ewkt), v.tags::jsonb
from (values
  ('F1', 'node', '1001', 'SRID=4326;POINT(21.0122 52.2297)',
   '{"shop": "supermarket", "brand:wikidata": "Q857182", "name": "Biedronka",
     "addr:street": "Marszałkowska", "addr:housenumber": "100", "addr:city": "Warszawa",
     "addr:postcode": "00-001"}'),
  -- U-shaped building: its centroid falls in the notch, outside the polygon.
  ('F2', 'way', '1002',
   'SRID=4326;POLYGON((19.9400 50.0600, 19.9410 50.0600, 19.9410 50.0606, 19.9408 50.0606,
                       19.9408 50.0602, 19.9402 50.0602, 19.9402 50.0606, 19.9400 50.0606,
                       19.9400 50.0600))',
   '{"shop": "supermarket", "brand": "LIDL", "building": "retail"}'),
  ('F3', 'n', '1003', 'SRID=4326;POINT(21.0500 52.2500)',
   '{"shop": "convenience", "name": "Zabka"}'),
  ('F4', 'node', '1004', 'SRID=4326;POINT(21.0600 52.2000)',
   '{"office": "company", "brand": "Biedronka", "brand:wikidata": "Q857182", "name": "Biedronka biuro"}'),
  ('F5', 'node', '1005', 'SRID=4326;POINT(21.0700 52.2100)',
   '{"shop": "supermarket", "brand": "Mila", "name": "Mila"}'),
  ('F6', 'node', '1006', 'SRID=4326;POINT(21.1000 52.3000)',
   '{"amenity": "vending_machine", "vending": "drinks;bottle_return", "operator": "Lidl"}'),
  ('F7', 'node', '1007', 'SRID=4326;POINT(21.1100 52.3100)',
   '{"amenity": "recycling", "recycling_type": "reverse_vending_machine", "recycling:cans": "yes"}'),
  ('F10', 'node', '1010', 'SRID=4326;POINT(13.4050 52.5200)',
   '{"shop": "supermarket", "brand": "Lidl", "brand:wikidata": "Q151954", "name": "Lidl",
     "addr:city": "Berlin", "addr:postcode": "10115"}'),
  -- Two separate parts: the centroid falls between them, outside both.
  ('F14', 'relation', '1014',
   'SRID=4326;MULTIPOLYGON(((20.950 52.400, 20.951 52.400, 20.951 52.401, 20.950 52.401, 20.950 52.400)),
                           ((20.953 52.400, 20.954 52.400, 20.954 52.401, 20.953 52.401, 20.953 52.400)))',
   '{"type": "multipolygon", "shop": "supermarket", "brand": "Kaufland", "name": "Kaufland"}'),
  ('F15', 'node', '1015', 'SRID=4326;POINT(21.1200 52.3200)',
   '{"amenity": "vending_machine", "vending": "drinks", "operator": "Lidl"}'),
  ('F16', 'n', '1016', 'SRID=4326;POINT(20.8300 52.2500)',
   '{"shop": "convenience", "brand": "Lewiatan", "name": "Lewiatan", "addr:place": "Stare Babice",
     "addr:housenumber": "12", "addr:postcode": "05-082"}'),
  -- Match order: brand:wikidata beats brand (F17), brand beats name (F18).
  ('F17', 'node', '1017', 'SRID=4326;POINT(21.2000 52.1000)',
   '{"shop": "supermarket", "brand:wikidata": "Q151954", "brand": "Biedronka"}'),
  ('F18', 'node', '1018', 'SRID=4326;POINT(21.2100 52.1100)',
   '{"shop": "supermarket", "brand": "Dino", "name": "Lidl"}'),
  -- An @id that is not all digits is untrusted input and is skipped.
  ('F19', 'node', '"abc"', 'SRID=4326;POINT(21.2200 52.1200)',
   '{"shop": "supermarket", "brand": "Biedronka", "name": "Biedronka F19"}'),
  -- shop=no and shop=vacant say there is no shop: a chain fuel station without one (F22, as on the
  -- real Auchan/Carrefour stations) and empty premises that kept the old name (F23).
  ('F22', 'node', '1022', 'SRID=4326;POINT(21.2300 52.1300)',
   '{"amenity": "fuel", "shop": "no", "brand": "Auchan", "brand:wikidata": "Q758603", "name": "Auchan"}'),
  ('F23', 'node', '1023', 'SRID=4326;POINT(21.2400 52.1400)',
   '{"shop": "vacant", "brand:wikidata": "Q2589061", "name": "Żabka"}'),
  -- Other shops share chain names (florists called Stokrotka, jewellers called Topaz), so a brand or
  -- name match needs a grocery shop value (F24, F25, F30 out; F26, F28 and F3 in). A brand:wikidata
  -- match keeps any shop value (F27).
  ('F24', 'node', '1024', 'SRID=4326;POINT(21.4000 52.0000)',
   '{"shop": "florist", "name": "Stokrotka"}'),
  ('F25', 'node', '1025', 'SRID=4326;POINT(21.4100 52.0100)',
   '{"shop": "jewelry", "brand": "Topaz", "name": "Topaz Jubiler"}'),
  ('F26', 'node', '1026', 'SRID=4326;POINT(21.4200 52.0200)',
   '{"shop": "supermarket", "name": "Stokrotka"}'),
  ('F27', 'node', '1027', 'SRID=4326;POINT(21.4300 52.0300)',
   '{"shop": "mall", "brand:wikidata": "Q758603", "name": "Auchan"}'),
  ('F28', 'node', '1028', 'SRID=4326;POINT(21.4400 52.0400)',
   '{"shop": "florist; convenience", "name": "Groszek"}'),
  ('F30', 'node', '1030', 'SRID=4326;POINT(21.4600 52.0600)',
   '{"shop": "yes", "name": "Żabka"}'),
  -- A standalone machine whose operator is the company behind Dino.
  ('F29', 'node', '1029', 'SRID=4326;POINT(21.4500 52.0500)',
   '{"amenity": "vending_machine", "vending": "bottle_return", "operator": "Dino Polska"}')
) v(label, osm_type, osm_id, ewkt, tags);

-- Geodesic offsets from F1: F8 40 m south, F9 60 m north, F13 10 m east, F12 a building 10 m west.
-- F12's way id is lower than F1's node id, so only the node-first rule can keep F1.
insert into fx (label, osm_type, osm_id, geom, tags)
select o.label, o.osm_type, o.osm_id::jsonb,
       case when o.building
            then extensions.st_expand(o.pt, 0.00003)
            else o.pt
       end,
       o.tags::jsonb
from (
  select v.*,
         extensions.st_project('SRID=4326;POINT(21.0122 52.2297)'::extensions.geography,
                               v.metres, radians(v.azimuth))::extensions.geometry as pt
  from (values
    ('F8', 'node', '1008', 40, 180, false, '{"amenity": "vending_machine", "vending": "bottle_return"}'),
    ('F9', 'node', '1009', 60, 0, false, '{"amenity": "vending_machine", "vending": "drinks; bottle_return"}'),
    ('F12', 'way', '12', 10, 270, true,
     '{"shop": "supermarket", "brand": "Biedronka", "brand:wikidata": "Q857182", "building": "retail"}'),
    ('F13', 'node', '1013', 10, 90, false, '{"shop": "convenience", "brand": "żabka"}')
  ) v(label, osm_type, osm_id, metres, azimuth, building, tags)
) o;

-- F11: 300 m west of box 14's west edge with a Polish postcode (1 km fallback gives 14).
-- F21 and F20: two Netto buildings 20 m apart; the lower way id (F20) is kept.
insert into fx (label, osm_type, osm_id, geom, tags)
values
  ('F11', 'node', '1011',
   extensions.st_project('SRID=4326;POINT(20.0 52.0)'::extensions.geography, 300, radians(270))
     ::extensions.geometry,
   '{"shop": "supermarket", "brand": "Dino", "brand:wikidata": "Q11694239", "addr:postcode": "05-123"}'),
  ('F21', 'w', '1021',
   extensions.st_expand(extensions.st_geomfromewkt('SRID=4326;POINT(21.30 52.15)'), 0.00003),
   '{"shop": "supermarket", "brand": "Netto", "brand:wikidata": "Q552652", "building": "retail"}'),
  ('F20', 'way', '1020',
   extensions.st_expand(extensions.st_project('SRID=4326;POINT(21.30 52.15)'::extensions.geography,
                                              20, radians(90))::extensions.geometry, 0.00003),
   '{"shop": "supermarket", "brand": "Netto", "brand:wikidata": "Q552652", "building": "retail"}');

-- osmium GeoJSONSeq line shape.
insert into staging.osm_lines (doc)
select jsonb_build_object(
         'type', 'Feature',
         'geometry', extensions.st_asgeojson(f.geom)::jsonb,
         'properties', f.tags || jsonb_build_object('@type', f.osm_type, '@id', f.osm_id))
from fx f;

-- Schema contract (01-09 and 01-10 consume it).
select has_table('staging', 'osm_lines', 'staging.osm_lines exists');
select has_table('staging', 'osm_candidates', 'staging.osm_candidates exists');
select results_eq(
  $$ select a.attname::text collate "default", t.typname::text collate "default", a.attnotnull
     from pg_attribute a
     join pg_type t on t.oid = a.atttypid
     where a.attrelid = 'staging.osm_candidates'::regclass and a.attnum > 0 and not a.attisdropped
     order by a.attnum $$,
  $$ values ('osm_type'::text, 'bpchar'::text, true), ('osm_id', 'int8', true), ('name', 'text', false),
            ('chain', 'text', true), ('kind', 'point_kind', true), ('street', 'text', false),
            ('house_number', 'text', false), ('city', 'text', false), ('postcode', 'text', false),
            ('location', 'geography', true), ('voivodeship', 'bpchar', false), ('is_shop', 'bool', true) $$,
  'osm_candidates has the contract columns in order');
select results_eq(
  $$ select g.type, g.srid from extensions.geography_columns g
     where g.f_table_schema = 'staging' and g.f_table_name = 'osm_candidates'
       and g.f_geography_column = 'location' $$,
  $$ values ('Point'::text, 4326) $$,
  'osm_candidates.location is geography(Point, 4326)');
select col_is_pk('staging', 'osm_candidates', array['osm_type', 'osm_id']::name[],
                 'the candidate key is (osm_type, osm_id)');
select is(pg_get_indexdef(to_regclass('staging.osm_candidates_location_gix')),
          'CREATE INDEX osm_candidates_location_gix ON staging.osm_candidates USING gist (location)',
          'osm_candidates has the GiST index osm_candidates_location_gix on location');
select function_returns('private', 'build_osm_candidates', '{}'::name[], 'integer',
                        'private.build_osm_candidates() returns integer');
select ok((select coalesce(p.proconfig, '{}') @> array['search_path=""']
           from pg_proc p
           join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'private' and p.proname = 'build_osm_candidates'),
          'build_osm_candidates pins search_path=""');

-- One build over the fixture.
select is(private.build_osm_candidates(), 18, 'build_osm_candidates returns the 18 expected candidates');

select results_eq(
  $$ select c.osm_type::text, c.osm_id, c.chain, c.kind::text, c.is_shop, c.voivodeship::text
     from staging.osm_candidates c
     order by c.osm_type, c.osm_id $$,
  $$ values ('n'::text, 1001::bigint, 'biedronka'::text, 'machine'::text, true, '14'::text),
            ('n', 1003, 'zabka', 'machine', true, '14'),
            ('n', 1006, 'lidl', 'machine', false, '14'),
            ('n', 1007, 'inne', 'machine', false, '14'),
            ('n', 1009, 'inne', 'machine', false, '14'),
            ('n', 1010, 'lidl', 'machine', true, null),
            ('n', 1011, 'dino', 'machine', true, '14'),
            ('n', 1013, 'zabka', 'machine', true, '14'),
            ('n', 1016, 'lewiatan', 'machine', true, '14'),
            ('n', 1017, 'lidl', 'machine', true, '14'),
            ('n', 1018, 'dino', 'machine', true, '14'),
            ('n', 1026, 'stokrotka', 'machine', true, '14'),
            ('n', 1027, 'auchan', 'machine', true, '14'),
            ('n', 1028, 'groszek', 'machine', true, '14'),
            ('n', 1029, 'dino', 'machine', false, '14'),
            ('r', 1014, 'kaufland', 'machine', true, '14'),
            ('w', 1002, 'lidl', 'machine', true, '12'),
            ('w', 1020, 'netto', 'machine', true, '14') $$,
  'the candidates are exactly the expected keys, chains, kinds (D-08) and voivodeships');

-- Shops: chain match (D-07, D-24).
select results_eq(
  $$ select c.name, c.street, c.house_number, c.city, c.postcode
     from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1001 $$,
  $$ values ('Biedronka', 'Marszałkowska', '100', 'Warszawa', '00-001') $$,
  'F1: the Biedronka node carries its name and all four address fields');
select is((select extensions.st_astext(c.location)
           from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1001),
          'POINT(21.0122 52.2297)',
          'F1: a node keeps its own coordinates');
select ok((select extensions.st_covers(f.geom, c.location::extensions.geometry)
           from staging.osm_candidates c, fx f
           where c.osm_type = 'w' and c.osm_id = 1002 and f.label = 'F2'),
          'F2: the LIDL way (upper-case brand) becomes one point inside its U-shaped building');
select ok((select bool_and(not extensions.st_covers(f.geom, extensions.st_centroid(f.geom)))
           from fx f where f.label in ('F2', 'F14')),
          'fixture check: the F2 and F14 centroids lie outside their shapes, so only st_pointonsurface passes');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1003),
          'zabka',
          'F3: a shop named "Zabka" without brand tags (short @type n) matches zabka through its name');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1004 $$,
                'F4: a Biedronka brand without a shop tag (office) is not a candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1005 $$,
                'F5: a shop outside the whitelist (Mila) is not a candidate');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1017),
          'lidl',
          'F17: brand:wikidata wins over a conflicting brand');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1018),
          'dino',
          'F18: brand wins over a conflicting name');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1013),
          'zabka',
          'F13: a lower-case Polish brand "żabka" matches the Żabka alias case-insensitively');
select results_eq(
  $$ select c.street, c.house_number, c.city, c.postcode
     from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1016 $$,
  $$ values ('Stare Babice', '12', null::text, '05-082') $$,
  'F16: a shop with only addr:place gets it as its street');
select ok((select extensions.st_covers(f.geom, c.location::extensions.geometry)
           from staging.osm_candidates c, fx f
           where c.osm_type = 'r' and c.osm_id = 1014 and f.label = 'F14'),
          'F14: the Kaufland multipolygon relation becomes one point (osm_type r) inside one of its parts');
select is_empty($$ select 1 from staging.osm_candidates c where c.name = 'Biedronka F19' $$,
                'F19: a feature whose @id is not all digits is skipped');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1022 $$,
                'F22: an Auchan fuel station tagged shop=no (no shop on site) is not a candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1023 $$,
                'F23: a Żabka tagged shop=vacant (empty premises) is not a candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1024 $$,
                'F24: a florist named "Stokrotka" (name-only match) is not a candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1025 $$,
                'F25: a jeweller with brand "Topaz" (brand-only match) is not a candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1030 $$,
                'F30: a shop=yes named "Żabka" (name-only match, no shop type) is not a candidate');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1026),
          'stokrotka',
          'F26: a supermarket named "Stokrotka" (name-only match) is a stokrotka candidate');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1027),
          'auchan',
          'F27: a brand:wikidata match keeps any shop value (an Auchan tagged shop=mall)');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1028),
          'groszek',
          'F28: a name-only shop list "florist; convenience" qualifies through its trimmed element');

-- Duplicates (Pitfall 7, PNT-03): same chain within 30 m collapses.
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'w' and c.osm_id = 12 $$,
                'F12: a Biedronka building 10 m from the Biedronka node collapses into the node');
select results_eq(
  $$ select c.osm_type::text, c.osm_id from staging.osm_candidates c
     where c.chain = 'netto' order by c.osm_type, c.osm_id $$,
  $$ values ('w'::text, 1020::bigint) $$,
  'F20/F21: of two Netto buildings 20 m apart only the lower way id is kept');

-- Machines: both schemes (D-07) and the 50 m merge (D-23).
select results_eq(
  $$ select c.chain, c.is_shop from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1006 $$,
  $$ values ('lidl'::text, false) $$,
  'F6: a vending machine with bottle_return in a ;-list takes its chain from operator Lidl');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1007),
          'inne',
          'F7: an amenity=recycling reverse_vending_machine without brand or operator falls back to inne');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1008 $$,
                'F8: a machine 40 m from the Biedronka node merges into the shop (D-23)');
select is((select c.chain from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1009),
          'inne',
          'F9: a machine 60 m from every shop ("drinks; bottle_return") is its own inne candidate');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1015 $$,
                'F15: a vending machine without bottle_return is not a candidate');
select results_eq(
  $$ select c.chain, c.is_shop from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1029 $$,
  $$ values ('dino'::text, false) $$,
  'F29: a standalone machine with operator "Dino Polska" takes chain dino');

-- Voivodeships (Pitfall 5).
select results_eq(
  $$ select c.chain, c.voivodeship::text from staging.osm_candidates c
     where c.osm_type = 'n' and c.osm_id = 1010 $$,
  $$ values ('lidl'::text, null::text) $$,
  'F10: a Lidl in Berlin (postcode 10115) stays a candidate with a null voivodeship');
select is((select c.voivodeship::text from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1011),
          '14',
          'F11: a Dino 300 m outside box 14 with postcode 05-123 gets 14 through the postcode fallback');

-- A rebuild starts from an empty table.
delete from staging.osm_lines where doc->'properties'->>'@id' = '1003';
select is(private.build_osm_candidates(), 17, 'a rebuild without the F3 line returns 17 candidates');
select is_empty($$ select 1 from staging.osm_candidates c where c.osm_type = 'n' and c.osm_id = 1003 $$,
                'after the rebuild no stale F3 row is left');

-- Server-side only (T-01-08-2).
select ok(not has_function_privilege('anon', 'private.build_osm_candidates()', 'execute'),
          'anon cannot execute build_osm_candidates');
select ok(not has_function_privilege('authenticated', 'private.build_osm_candidates()', 'execute'),
          'authenticated cannot execute build_osm_candidates');
select is(tests.sqlstate_as('anon', 'select private.build_osm_candidates()'), '42501',
          'anon calling build_osm_candidates gets 42501');
select is(tests.sqlstate_as('authenticated', 'select private.build_osm_candidates()'), '42501',
          'authenticated calling build_osm_candidates gets 42501');

select * from finish();
rollback;
