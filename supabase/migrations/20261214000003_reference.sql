-- Reference data: the chain whitelist (D-07, D-23, D-24) and the 16 voivodeships (D-10).
-- RLS on, no policies, no grants: clients read them only through RPCs.

-- aliases hold exact-case OSM brand/name spellings, also matched against machine operators. The
-- seed matches them case-insensitively in SQL, and the osmium filter receives them verbatim (it is
-- case-sensitive).
create table public.chains (
  code text primary key check (code ~ '^[a-z0-9_]+$'),
  display_name text not null,
  wikidata text[] not null default '{}',
  aliases text[] not null default '{}'
);
alter table public.chains enable row level security;

-- Brand Q-ids from the name-suggestion-index, checked against Wikidata on 2026-12-14.
insert into public.chains (code, display_name, wikidata, aliases) values
  ('biedronka', 'Biedronka', '{Q857182}', '{Biedronka}'),
  ('lidl', 'Lidl', '{Q151954}', '{Lidl}'),
  ('zabka', 'Żabka', '{Q2589061}', '{Żabka,Zabka}'),
  ('kaufland', 'Kaufland', '{Q685967}', '{Kaufland}'),
  ('auchan', 'Auchan', '{Q758603}', '{Auchan}'),
  ('carrefour', 'Carrefour', '{Q217599,Q2689639,Q2940190}',
   '{Carrefour,"Carrefour Market","Carrefour Express"}'),
  -- Dino Polska is the operator tag on Dino's machines.
  ('dino', 'Dino', '{Q11694239}', '{Dino,"Dino Polska"}'),
  ('netto', 'Netto', '{Q552652}', '{Netto}'),
  ('stokrotka', 'Stokrotka', '{Q9345945,Q110801183,Q110801045,Q110801119}',
   '{Stokrotka,"Stokrotka Market","Stokrotka Optima","Stokrotka Express"}'),
  ('lewiatan', 'Lewiatan', '{Q11755396}', '{Lewiatan}'),
  ('polomarket', 'POLOmarket', '{Q11821937}', '{POLOmarket,Polomarket}'),
  ('aldi', 'Aldi', '{Q41171373}', '{Aldi,ALDI}'),
  ('intermarche', 'Intermarché', '{Q3153200,Q98278038}',
   '{Intermarché,Intermarche,"Intermarché Super"}'),
  ('delikatesy_centrum', 'Delikatesy Centrum', '{Q11693824}', '{"Delikatesy Centrum"}'),
  ('leclerc', 'E.Leclerc', '{Q1273376}', '{E.Leclerc,"E. Leclerc",Leclerc}'),
  ('topaz', 'Topaz', '{Q11837058}', '{Topaz}'),
  ('chata_polska', 'Chata Polska', '{Q61994406}', '{"Chata Polska"}'),
  ('spar', 'Spar', '{Q610492,Q12309283}', '{Spar,SPAR,Eurospar,EUROSPAR}'),
  ('arhelan', 'Arhelan', '{Q121945016}', '{Arhelan}'),
  ('spolem', 'Społem', '{Q11826043}', '{Społem,Spolem}'),
  ('groszek', 'Groszek', '{Q9280965}', '{Groszek}'),
  -- Standalone machines with no whitelisted shop nearby (D-23).
  ('inne', 'Inne', '{}', '{}');

-- TERYT codes are the even numbers 02..32.
create table public.voivodeships (
  teryt char(2) primary key check (teryt ~ '^(0[2468]|[12][02468]|3[02])$'),
  name text not null unique
);
alter table public.voivodeships enable row level security;

insert into public.voivodeships (teryt, name) values
  ('02', 'dolnośląskie'),
  ('04', 'kujawsko-pomorskie'),
  ('06', 'lubelskie'),
  ('08', 'lubuskie'),
  ('10', 'łódzkie'),
  ('12', 'małopolskie'),
  ('14', 'mazowieckie'),
  ('16', 'opolskie'),
  ('18', 'podkarpackie'),
  ('20', 'podlaskie'),
  ('22', 'pomorskie'),
  ('24', 'śląskie'),
  ('26', 'świętokrzyskie'),
  ('28', 'warmińsko-mazurskie'),
  ('30', 'wielkopolskie'),
  ('32', 'zachodniopomorskie');
