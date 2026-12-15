-- Seed slice 2 (DATA-01, SC-2): reconcile the candidates with public.points.
-- Re-running on the same load changes nothing (D-11). A changed feature is updated in place; a
-- vanished one is soft-hidden, never deleted, and comes back when OSM re-adds it (D-12). A broken
-- load can never hide the map (Pitfall 8), and every run is logged.
-- No grants: private grants no USAGE to client roles (01-03 lockdown).

-- One row per seed run. source_timestamp is the extract's OSM replication timestamp.
create table private.seed_runs (
  id bigint generated always as identity primary key,
  ran_at timestamptz not null default now(),
  source_timestamp text,
  inserted integer not null,
  updated integer not null,
  hidden integer not null,
  restored integer not null,
  skipped_outside integer not null,
  candidates integer not null
);

-- Rebuilds the candidates, then reconciles the Polish ones with public.points on (osm_type, osm_id).
-- Counts:
--   inserted         new rows
--   updated          visible rows whose fields changed
--   hidden           visible OSM rows with no Polish candidate, now soft-hidden
--   restored         hidden rows that are Polish candidates again; a restored row that also changed
--                    counts once, as restored
--   skipped_outside  candidates with a null voivodeship (outside Poland, Pitfall 5), never upserted
--   candidates       Polish candidates
-- seed_guard: fewer Polish candidates than p_min_ratio x the visible OSM points means a truncated or
-- broken load, so the function raises before any write. Rows with source 'user' are never touched.
create function private.apply_osm_points(p_min_ratio numeric default 0.8)
returns table (inserted integer, updated integer, hidden integer, restored integer,
               skipped_outside integer, candidates integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_candidates integer;
  v_outside integer;
  v_active integer;
  v_restored integer;
  v_inserted integer;
  v_affected integer;
  v_hidden integer;
begin
  -- A null ratio would make the guard comparison null and switch the guard off.
  if p_min_ratio is null or p_min_ratio < 0 or p_min_ratio > 1 then
    raise exception 'seed_guard: min ratio must be between 0 and 1, got %', p_min_ratio
      using errcode = '22023';
  end if;

  perform private.build_osm_candidates();

  select count(*) filter (where c.voivodeship is not null),
         count(*) filter (where c.voivodeship is null)
  into v_candidates, v_outside
  from staging.osm_candidates c;

  select count(*) into v_active
  from public.points p
  where p.source = 'osm' and p.removed_at is null;

  if v_active > 0 and v_candidates < p_min_ratio * v_active then
    raise exception 'seed_guard: % candidates for % active OSM points', v_candidates, v_active;
  end if;

  select count(*) into v_restored
  from public.points p
  join staging.osm_candidates c on c.osm_type = p.osm_type and c.osm_id = p.osm_id
  where c.voivodeship is not null and p.removed_at is not null;

  -- An unchanged row fails the WHERE and is not written at all, so a re-run returns no rows.
  -- Geography has no exact equality operator, so location is compared through its WKB bytes.
  -- A returned row with xmax = 0 was inserted; any other returned row was updated or restored.
  with upserted as (
    insert into public.points as p
      (osm_type, osm_id, name, chain, kind, source, street, house_number, city, postcode, location,
       voivodeship)
    select c.osm_type, c.osm_id, c.name, c.chain, c.kind, 'osm', c.street, c.house_number, c.city,
           c.postcode, c.location, c.voivodeship
    from staging.osm_candidates c
    where c.voivodeship is not null
    on conflict (osm_type, osm_id) do update
    set name = excluded.name,
        chain = excluded.chain,
        kind = excluded.kind,
        source = excluded.source,
        street = excluded.street,
        house_number = excluded.house_number,
        city = excluded.city,
        postcode = excluded.postcode,
        location = excluded.location,
        voivodeship = excluded.voivodeship,
        removed_at = null,
        updated_at = now()
    where (p.name, p.chain, p.kind, p.street, p.house_number, p.city, p.postcode, p.voivodeship,
           p.removed_at, extensions.st_asbinary(p.location))
          is distinct from
          (excluded.name, excluded.chain, excluded.kind, excluded.street, excluded.house_number,
           excluded.city, excluded.postcode, excluded.voivodeship, null::timestamptz,
           extensions.st_asbinary(excluded.location))
    returning (p.xmax = 0) as is_insert
  )
  select count(*) filter (where u.is_insert), count(*)
  into v_inserted, v_affected
  from upserted u;

  -- Soft-hide (D-12): OSM rows only, and only visible ones, so a re-run hides nothing again.
  update public.points p
  set removed_at = now(), updated_at = now()
  where p.source = 'osm'
    and p.removed_at is null
    and not exists (
      select 1
      from staging.osm_candidates c
      where c.osm_type = p.osm_type and c.osm_id = p.osm_id and c.voivodeship is not null);
  get diagnostics v_hidden = row_count;

  return query
    select v_inserted, v_affected - v_inserted - v_restored, v_hidden, v_restored, v_outside,
           v_candidates;
end
$$;

-- The one call tools/seed/seed.sh makes: rebuild the voivodeships when boundary lines are staged,
-- apply the points, log the run and empty staging so it does not linger in the 500 MB database.
-- One call is one transaction: a seed_guard or voivodeship_guard failure leaves the points, the
-- voivodeship parts, the run log and staging exactly as they were.
create function private.apply_osm_seed(p_source_timestamp text default null,
                                       p_min_ratio numeric default 0.8)
returns table (inserted integer, updated integer, hidden integer, restored integer,
               skipped_outside integer, candidates integer)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_run record;
begin
  if exists (select 1 from staging.boundary_lines) then
    perform private.rebuild_voivodeships();
  end if;

  select r.* into strict v_run from private.apply_osm_points(p_min_ratio) r;

  insert into private.seed_runs
    (source_timestamp, inserted, updated, hidden, restored, skipped_outside, candidates)
  values
    (p_source_timestamp, v_run.inserted, v_run.updated, v_run.hidden, v_run.restored,
     v_run.skipped_outside, v_run.candidates);

  truncate staging.osm_lines, staging.boundary_lines, staging.osm_candidates;

  return query
    select v_run.inserted, v_run.updated, v_run.hidden, v_run.restored, v_run.skipped_outside,
           v_run.candidates;
end
$$;

-- Server-side only: the seed runs as postgres; clients never call these.
revoke all on function private.apply_osm_points(numeric) from public, anon, authenticated;
revoke all on function private.apply_osm_seed(text, numeric) from public, anon, authenticated;
