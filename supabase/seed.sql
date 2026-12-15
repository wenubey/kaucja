-- Local development and CI HTTP smoke only: supabase db reset applies this file, db push never does.
-- Four Warszawa points within 1.5 km of (52.2297, 21.0122). Negative osm_ids can never collide
-- with real OSM ids, so prod can be checked for leaked fixtures.
insert into public.points
  (osm_type, osm_id, name, chain, kind, source, street, house_number, city, postcode, location, voivodeship)
values
  ('n', -1, 'Biedronka', 'biedronka', 'machine', 'osm', 'Marszałkowska', '104', 'Warszawa', '00-017',
   extensions.st_setsrid(extensions.st_makepoint(21.0105, 52.2310), 4326)::extensions.geography, '14'),
  ('n', -2, 'Lidl', 'lidl', 'machine', 'osm', 'Świętokrzyska', '30', 'Warszawa', '00-116',
   extensions.st_setsrid(extensions.st_makepoint(21.0150, 52.2265), 4326)::extensions.geography, '14'),
  ('n', -3, 'Żabka', 'zabka', 'machine', 'osm', 'Emilii Plater', '47', 'Warszawa', '00-118',
   extensions.st_setsrid(extensions.st_makepoint(21.0170, 52.2320), 4326)::extensions.geography, '14'),
  ('n', -4, 'Dino', 'dino', 'machine', 'osm', 'Złota', '59', 'Warszawa', '00-120',
   extensions.st_setsrid(extensions.st_makepoint(21.0050, 52.2250), 4326)::extensions.geography, '14')
on conflict on constraint points_osm_key do nothing;
