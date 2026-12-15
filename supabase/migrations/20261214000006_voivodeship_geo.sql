-- Voivodeship assignment (D-09, D-10): every point learns its TERYT code from the admin_level=4
-- boundary polygons of the same Geofabrik extract. The seed (01-08) and user-suggested points
-- (Phase 4) both call private.voivodeship_for.
-- No RLS on these tables: private and staging grant no USAGE to client roles (01-03 lockdown).

-- Raw osmium GeoJSONSeq lines (export with -a type,id), loaded with psql \copy.
create table staging.boundary_lines (doc jsonb not null);

-- One row per polygon part. st_subdivide keeps parts small, so GiST lookups stay fast.
create table private.voivodeship_parts (
  id bigint generated always as identity primary key,
  teryt char(2) not null references public.voivodeships (teryt),
  geom extensions.geometry(Polygon, 4326) not null
);
create index voivodeship_parts_gix on private.voivodeship_parts using gist (geom);

-- Strict containment first; a point on a boundary counts as inside. Ties on a shared border
-- resolve to the lower TERYT, so re-seeds stay stable. The fallback is only for coast, pier and
-- border slivers: addresses that look Polish (NN-NNN) and lie within 1 km. There is never an
-- unbounded nearest fallback, because the extract also holds foreign shops (Pitfall 5).
create function private.voivodeship_for(p_geom extensions.geometry, p_postcode text default null)
returns char(2)
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (select vp.teryt from private.voivodeship_parts vp
      where extensions.st_covers(vp.geom, p_geom)
      order by vp.teryt
      limit 1),
    (select vp.teryt from private.voivodeship_parts vp
      where p_postcode ~ '^[0-9]{2}-[0-9]{3}$'
        and extensions.st_dwithin(vp.geom::extensions.geography, p_geom::extensions.geography, 1000)
      order by vp.geom operator(extensions.<->) p_geom, vp.teryt
      limit 1));
$$;

-- Replaces all parts with the administrative admin_level=4 relations whose teryt:terc is a known
-- TERYT code. Neighbours' admin_level=4 relations carry no teryt:terc and drop out (Pitfall 6).
-- Fewer than 16 codes means a broken load: the raise rolls back the delete, so the previous
-- parts stay in place. Returns the number of distinct TERYT codes loaded.
create function private.rebuild_voivodeships()
returns integer
language plpgsql
set search_path = ''
as $$
declare
  v_found integer;
begin
  delete from private.voivodeship_parts;

  insert into private.voivodeship_parts (teryt, geom)
  select v.teryt,
         (extensions.st_dump(extensions.st_subdivide(extensions.st_collectionextract(
            extensions.st_makevalid(extensions.st_setsrid(
              extensions.st_geomfromgeojson(b.doc->>'geometry'), 4326)), 3), 255))).geom
  from staging.boundary_lines b
  join public.voivodeships v on v.teryt::text = b.doc->'properties'->>'teryt:terc'
  where b.doc->'properties'->>'@type' in ('relation', 'r')
    and b.doc->'properties'->>'boundary' = 'administrative'
    and b.doc->'properties'->>'admin_level' = '4';

  select count(distinct vp.teryt) into v_found from private.voivodeship_parts vp;
  if v_found < 16 then
    raise exception 'voivodeship_guard: expected 16 TERYT codes, found %', v_found;
  end if;

  return v_found;
end
$$;

-- Server-side only: the seed runs as postgres; clients never call these.
revoke all on function private.voivodeship_for(extensions.geometry, text) from public, anon, authenticated;
revoke all on function private.rebuild_voivodeships() from public, anon, authenticated;
