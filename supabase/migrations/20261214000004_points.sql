-- Return points (DATA-01): one row per shop or standalone machine.
create type public.point_kind as enum ('machine', 'manual');
create type public.point_source as enum ('osm', 'user');

create table public.points (
  id bigint generated always as identity primary key,
  osm_type char(1) check (osm_type in ('n', 'w', 'r')),
  osm_id bigint,
  name text,
  chain text not null references public.chains (code),
  -- D-08: a seeded shop counts as a machine until users report otherwise.
  kind public.point_kind not null default 'machine',
  source public.point_source not null,
  street text,
  house_number text,
  city text,
  postcode text,
  location extensions.geography(Point, 4326) not null,
  voivodeship char(2) not null references public.voivodeships (teryt),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  -- D-12: soft-hidden when it disappears from OSM; restored if OSM re-adds it.
  removed_at timestamptz,
  -- Re-seeds upsert on the OSM key. NULLs are distinct, so user rows never collide.
  constraint points_osm_key unique (osm_type, osm_id),
  constraint points_osm_source check ((source = 'osm') = (osm_id is not null and osm_type is not null))
);

-- Near-me queries only ever look at visible points.
create index points_location_active_gix on public.points using gist (location) where removed_at is null;

alter table public.points enable row level security;
