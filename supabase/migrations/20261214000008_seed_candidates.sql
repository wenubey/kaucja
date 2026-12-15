-- Seed slice 1 (DATA-01): raw osmium features become candidate points, one per real place.
-- The real seed (tools/seed) and the pgTAP fixture run the same function (D-11).
-- No RLS on these tables: staging and private grant no USAGE to client roles (01-03 lockdown).

-- Raw osmium GeoJSONSeq lines (export with -a type,id), loaded with psql \copy.
create table staging.osm_lines (doc jsonb not null);

-- One row per candidate; 01-09 reconciles them with public.points on (osm_type, osm_id).
create table staging.osm_candidates (
  osm_type char(1) not null check (osm_type in ('n', 'w', 'r')),
  osm_id bigint not null,
  name text,
  chain text not null,
  kind public.point_kind not null,
  street text,
  house_number text,
  city text,
  postcode text,
  location extensions.geography(Point, 4326) not null,
  -- Null means outside Poland (Pitfall 5); 01-09 counts and drops those rows.
  voivodeship char(2),
  is_shop boolean not null,
  primary key (osm_type, osm_id)
);
-- Backs the 30 m duplicate and 50 m machine-merge checks (st_dwithin on geography).
create index osm_candidates_location_gix on staging.osm_candidates using gist (location);

-- Truncates and rebuilds staging.osm_candidates from staging.osm_lines; returns the row count.
-- Rule order:
--   1. Shops: a shop tag plus a whitelisted chain (D-07, D-24), matched by brand:wikidata, else
--      brand, else name, case-insensitively against chains.aliases. Every shop is kind machine (D-08).
--      shop=no (a fuel station without a shop) and shop=vacant (empty premises) are not shops.
--      Other shops share chain names (florists called Stokrotka, jewellers called Topaz), so a brand
--      or name match also needs a grocery shop value: one element of a ;-list is enough, and
--      shop=yes does not count. A brand:wikidata match names the chain itself and keeps any value.
--   2. Same-chain shops within 30 m collapse (Pitfall 7, PNT-03): the node wins, then the lowest
--      (osm_type, osm_id). One set-based delete, so a row also goes when its only higher-ranked
--      neighbour is itself removed.
--   3. Machines (both tagging schemes): one within 50 m of a remaining shop merges into it (D-23);
--      every other one is its own point, chain by brand:wikidata, brand or operator, else inne.
--   4. Voivodeship from private.voivodeship_for; null means outside Poland.
-- Ways and relations become one point through st_pointonsurface (D-07). Tag values are untrusted
-- (anyone can edit OSM), so they are only compared as data, never turned into SQL.
create function private.build_osm_candidates()
returns integer
language plpgsql
set search_path = ''
as $$
declare
  v_count integer;
begin
  truncate staging.osm_candidates;

  insert into staging.osm_candidates
    (osm_type, osm_id, name, chain, kind, street, house_number, city, postcode, location, is_shop)
  select f.osm_type, f.osm_id, f.p->>'name', m.code, 'machine',
         coalesce(f.p->>'addr:street', f.p->>'addr:place'), f.p->>'addr:housenumber',
         f.p->>'addr:city', f.p->>'addr:postcode', g.pt::extensions.geography, true
  from (
    select left(l.doc->'properties'->>'@type', 1) as osm_type,
           (l.doc->'properties'->>'@id')::bigint as osm_id,
           l.doc->'properties' as p,
           l.doc->>'geometry' as geometry,
           exists (select 1
                   from unnest(string_to_array(l.doc->'properties'->>'shop', ';')) s
                   where btrim(s) in ('supermarket', 'convenience', 'general', 'department_store',
                                      'grocery', 'deli', 'greengrocer', 'variety_store')) as grocery
    from staging.osm_lines l
    where l.doc->'properties'->>'@id' ~ '^[0-9]{1,18}$'
      and left(l.doc->'properties'->>'@type', 1) in ('n', 'w', 'r')
      and l.doc->'properties' ? 'shop'
      and l.doc->'properties'->>'shop' not in ('no', 'vacant')
  ) f
  cross join lateral (
    select c.code
    from public.chains c
    cross join lateral (
      select case
               when f.p->>'brand:wikidata' = any(c.wikidata) then 1
               when exists (select 1 from unnest(c.aliases) a where lower(a) = lower(f.p->>'brand')) then 2
               when exists (select 1 from unnest(c.aliases) a where lower(a) = lower(f.p->>'name')) then 3
             end as rank
    ) r
    where c.code <> 'inne' and r.rank is not null and (r.rank = 1 or f.grocery)
    order by r.rank, c.code
    limit 1
  ) m
  cross join lateral (
    select extensions.st_setsrid(extensions.st_geomfromgeojson(f.geometry), 4326) as geom
  ) raw
  cross join lateral (
    select case extensions.geometrytype(raw.geom)
             when 'POINT' then raw.geom
             when 'POLYGON' then extensions.st_pointonsurface(raw.geom)
             when 'MULTIPOLYGON' then extensions.st_pointonsurface(raw.geom)
           end as pt
  ) g
  where g.pt is not null and not extensions.st_isempty(g.pt)
  on conflict (osm_type, osm_id) do nothing;

  -- Fresh statistics, so the planner takes the GiST index for the proximity joins below.
  analyze staging.osm_candidates;

  -- A plain EXISTS lets the planner hash-join on chain and test st_dwithin on every same-chain
  -- pair (about 80 s for 25k shops). The LIMIT 1 lateral cannot be flattened, so each candidate
  -- makes one GiST probe instead.
  delete from staging.osm_candidates d
  using (
    select x.osm_type, x.osm_id
    from staging.osm_candidates x
    cross join lateral (
      select 1
      from staging.osm_candidates k
      where extensions.st_dwithin(k.location, x.location, 30)
        and k.chain = x.chain
        and (k.osm_type <> 'n', k.osm_type, k.osm_id) < (x.osm_type <> 'n', x.osm_type, x.osm_id)
      limit 1
    ) higher
  ) dup
  where d.osm_type = dup.osm_type and d.osm_id = dup.osm_id;

  insert into staging.osm_candidates
    (osm_type, osm_id, name, chain, kind, street, house_number, city, postcode, location, is_shop)
  select f.osm_type, f.osm_id, f.p->>'name', coalesce(m.code, 'inne'), 'machine',
         coalesce(f.p->>'addr:street', f.p->>'addr:place'), f.p->>'addr:housenumber',
         f.p->>'addr:city', f.p->>'addr:postcode', g.pt::extensions.geography, false
  from (
    select left(l.doc->'properties'->>'@type', 1) as osm_type,
           (l.doc->'properties'->>'@id')::bigint as osm_id,
           l.doc->'properties' as p,
           l.doc->>'geometry' as geometry
    from staging.osm_lines l
    where l.doc->'properties'->>'@id' ~ '^[0-9]{1,18}$'
      and left(l.doc->'properties'->>'@type', 1) in ('n', 'w', 'r')
      and ((l.doc->'properties'->>'amenity' = 'vending_machine'
            and exists (select 1
                        from unnest(string_to_array(l.doc->'properties'->>'vending', ';')) v
                        where btrim(v) = 'bottle_return'))
        or (l.doc->'properties'->>'amenity' = 'recycling'
            and l.doc->'properties'->>'recycling_type' = 'reverse_vending_machine'))
  ) f
  left join lateral (
    select c.code
    from public.chains c
    cross join lateral (
      select case
               when f.p->>'brand:wikidata' = any(c.wikidata) then 1
               when exists (select 1 from unnest(c.aliases) a where lower(a) = lower(f.p->>'brand')) then 2
               when exists (select 1 from unnest(c.aliases) a where lower(a) = lower(f.p->>'operator')) then 3
             end as rank
    ) r
    where c.code <> 'inne' and r.rank is not null
    order by r.rank, c.code
    limit 1
  ) m on true
  cross join lateral (
    select extensions.st_setsrid(extensions.st_geomfromgeojson(f.geometry), 4326) as geom
  ) raw
  cross join lateral (
    select case extensions.geometrytype(raw.geom)
             when 'POINT' then raw.geom
             when 'POLYGON' then extensions.st_pointonsurface(raw.geom)
             when 'MULTIPOLYGON' then extensions.st_pointonsurface(raw.geom)
           end as pt
  ) g
  where g.pt is not null and not extensions.st_isempty(g.pt)
    and not exists (
      select 1
      from staging.osm_candidates s
      where s.is_shop
        and extensions.st_dwithin(s.location, g.pt::extensions.geography, 50)
    )
  on conflict (osm_type, osm_id) do nothing;

  update staging.osm_candidates c
  set voivodeship = private.voivodeship_for(c.location::extensions.geometry, c.postcode);

  select count(*) into v_count from staging.osm_candidates;
  return v_count;
end
$$;

-- Server-side only: the seed runs as postgres; clients never call it.
revoke all on function private.build_osm_candidates() from public, anon, authenticated;
