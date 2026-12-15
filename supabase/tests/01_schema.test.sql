-- Schema objects for the walking skeleton (DATA-01, DATA-03; D-07, D-08, D-10, D-13, D-23, D-24).
begin;
select plan(21);

-- PostGIS lives in extensions, never in public (spatial_ref_sys would be exposed).
select is((select e.extnamespace::regnamespace::text from pg_extension e where e.extname = 'postgis'),
          'extensions', 'postgis is installed in schema extensions');
select hasnt_table('public', 'spatial_ref_sys', 'public.spatial_ref_sys does not exist');

select has_schema('private', 'schema private exists');
select has_schema('staging', 'schema staging exists');

-- D-13: bigint identity primary key.
select is((select format_type(a.atttypid, a.atttypmod) from pg_attribute a
           where a.attrelid = to_regclass('public.points') and a.attname = 'id'),
          'bigint', 'points.id is bigint');
select is((select a.attidentity::text from pg_attribute a
           where a.attrelid = to_regclass('public.points') and a.attname = 'id'),
          'a', 'points.id is generated always as identity');
select col_is_pk('public', 'points', 'id', 'points.id is the primary key');

select columns_are('public', 'points',
                   array['id', 'osm_type', 'osm_id', 'name', 'chain', 'kind', 'source', 'street',
                         'house_number', 'city', 'postcode', 'location', 'voivodeship',
                         'created_at', 'updated_at', 'removed_at'],
                   'points has exactly the D-14 static columns plus bookkeeping');
select col_is_unique('public', 'points', array['osm_type', 'osm_id'],
                     'the OSM key (osm_type, osm_id) is unique');
select has_index('public', 'points', 'points_location_active_gix',
                 'points has the location index');
select ok(coalesce((select am.amname = 'gist'
                           and pg_get_expr(i.indpred, i.indrelid) ~ 'removed_at IS NULL'
                    from pg_index i
                    join pg_class ic on ic.oid = i.indexrelid
                    join pg_am am on am.oid = ic.relam
                    where i.indrelid = to_regclass('public.points')
                      and ic.relname = 'points_location_active_gix'), false),
          'the location index is GiST and covers only rows that are not removed');
select ok(coalesce((select t.typnamespace = 'extensions'::regnamespace
                           and format_type(a.atttypid, a.atttypmod) ~ '^(extensions\.)?geography\(Point,4326\)$'
                    from pg_attribute a
                    join pg_type t on t.oid = a.atttypid
                    where a.attrelid = to_regclass('public.points') and a.attname = 'location'), false),
          'points.location is extensions.geography(Point,4326)');

-- D-08: a seeded shop counts as a machine until users say otherwise.
select enum_has_labels('public', 'point_kind', array['machine', 'manual'],
                       'point_kind is machine or manual');
select enum_has_labels('public', 'point_source', array['osm', 'user'],
                       'point_source is osm or user');
select ok(coalesce((select pg_get_expr(d.adbin, d.adrelid) like '''machine''::%point_kind'
                    from pg_attrdef d
                    join pg_attribute a on a.attrelid = d.adrelid and a.attnum = d.adnum
                    where d.adrelid = to_regclass('public.points') and a.attname = 'kind'), false),
          'points.kind defaults to machine');

-- D-10 and D-07: points reference a voivodeship TERYT code and a whitelisted chain.
select fk_ok('public', 'points', 'voivodeship', 'public', 'voivodeships', 'teryt',
             'points.voivodeship references voivodeships.teryt');
select fk_ok('public', 'points', 'chain', 'public', 'chains', 'code',
             'points.chain references chains.code');

select set_eq($$ select v.teryt::text from public.voivodeships v $$,
              array['02', '04', '06', '08', '10', '12', '14', '16',
                    '18', '20', '22', '24', '26', '28', '30', '32'],
              'voivodeships holds exactly the 16 TERYT codes');

-- D-24 whitelist plus inne for standalone machines (D-23).
select set_eq($$ select c.code from public.chains c $$,
              array['biedronka', 'lidl', 'zabka', 'kaufland', 'auchan', 'carrefour', 'dino',
                    'netto', 'stokrotka', 'lewiatan', 'polomarket', 'aldi', 'intermarche',
                    'delikatesy_centrum', 'leclerc', 'topaz', 'chata_polska', 'spar', 'arhelan',
                    'spolem', 'groszek', 'inne'],
              'chains holds exactly the 22 codes');
select is_empty($$ select c.code from public.chains c
                   where c.code <> 'inne'
                     and (cardinality(c.wikidata) = 0
                          or exists (select 1 from unnest(c.wikidata) q where q !~ '^Q[0-9]+$')) $$,
                'every chain except inne has well-formed brand:wikidata Q-ids');

select throws_ok($$ insert into public.points (chain, source, location, voivodeship)
                    values ('biedronka', 'osm', 'SRID=4326;POINT(21.0122 52.2297)', '14') $$,
                 '23514', null, 'an osm point without osm_type and osm_id is rejected');

select * from finish();
rollback;
