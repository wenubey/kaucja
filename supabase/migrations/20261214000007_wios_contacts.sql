-- WIOŚ contacts (D-19): one voivodeship environmental protection inspectorate per TERYT code.
-- Phase 6 routes a complaint about a shop to the WIOŚ of the shop's voivodeship.
-- RLS on, no policies, no grants: clients read the rows only through list_wios_contacts().
create table public.wios_contacts (
  teryt char(2) primary key references public.voivodeships (teryt),
  name text not null,
  complaint_url text not null check (complaint_url like 'https://%'),
  email text not null check (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[a-z]{2,}$'),
  -- The developer's sign-off date for the row (D-21).
  verified_at date not null
);
alter table public.wios_contacts enable row level security;

-- Copied verbatim from the WIOŚ table in LEGAL_SOURCES.md, every row signed off on 2026-12-15.
insert into public.wios_contacts (teryt, name, complaint_url, email, verified_at) values
  ('02', 'WIOŚ we Wrocławiu', 'https://www.wroclaw.wios.gov.pl/skargi-i-wnioski/',
   'wios@wroclaw.wios.gov.pl', date '2026-12-15'),
  ('04', 'WIOŚ w Bydgoszczy', 'https://wios.bydgoszcz.pl/skargi-i-interwencje/skargi-i-interwencje/',
   'wios@wios.bydgoszcz.pl', date '2026-12-15'),
  ('06', 'WIOŚ w Lublinie', 'https://www.wios.lublin.pl/punkt-obslugi-klienta/zlozenie-interwencji/',
   'sekretariat@wios.lublin.pl', date '2026-12-15'),
  ('08', 'WIOŚ w Zielonej Górze', 'https://bip.zgora.wios.gov.pl/50/Skargi_i_wnioski/',
   'wios@zgora.wios.gov.pl', date '2026-12-15'),
  ('10', 'WIOŚ w Łodzi', 'https://www.wios.lodz.pl/bip/Skargi_i_wnioski,185',
   'sekretariat@wios.lodz.pl', date '2026-12-15'),
  ('12', 'WIOŚ w Krakowie', 'https://krakow.wios.gov.pl/wniosek-o-interwencje/',
   'zglosinterwencje@krakow.wios.gov.pl', date '2026-12-15'),
  ('14', 'WIOŚ w Warszawie',
   'https://www.gov.pl/web/wios-warszawa/jak-postepowac-w-przypadku-dostrzezenia-problemu-srodowiskowego',
   'interwencje@warszawa.wios.gov.pl', date '2026-12-15'),
  ('16', 'WIOŚ w Opolu', 'https://www.gov.pl/web/wios-opole/zalatwianie-spraw-w-wios-opole',
   'poczta@opole.wios.gov.pl', date '2026-12-15'),
  ('18', 'WIOŚ w Rzeszowie', 'https://www.gov.pl/web/wios-rzeszow/zgloszenie-naruszenia-przepisow',
   'wios@wios.rzeszow.pl', date '2026-12-15'),
  ('20', 'WIOŚ w Białymstoku', 'https://www.gov.pl/web/wios-bialystok/zglaszanie-interwencji',
   'sekretariat@bialystok.wios.gov.pl', date '2026-12-15'),
  ('22', 'WIOŚ w Gdańsku', 'https://www.gov.pl/web/wios-gdansk/zglos-interwencje-srodowiskowa',
   'sekretariat@gdansk.wios.gov.pl', date '2026-12-15'),
  ('24', 'WIOŚ w Katowicach',
   'https://www.gov.pl/web/wios-katowice/zgloszenia-przypadkow-naruszenia-przepisow-z-zakresu-ochrony-srodowiska',
   'sekretariat@katowice.wios.gov.pl', date '2026-12-15'),
  ('26', 'WIOŚ w Kielcach', 'https://kielce.wios.gov.pl/kontakt/',
   'sekretariat@kielce.wios.gov.pl', date '2026-12-15'),
  ('28', 'WIOŚ w Olsztynie', 'https://www.gov.pl/web/wios-olsztyn/kontakt',
   'sekretariat@wios.olsztyn.pl', date '2026-12-15'),
  ('30', 'WIOŚ w Poznaniu',
   'https://poznan.wios.gov.pl/zalatwianie-spraw/przyjmowanie-i-zalatwianie-spraw/skladanie-i-zalatwianie-skarg-i-wnioskow/',
   'sekretariat@poznan.wios.gov.pl', date '2026-12-15'),
  ('32', 'WIOŚ w Szczecinie', 'https://wios.szczecin.pl/chapter_16047.asp',
   'wios@wios.szczecin.pl', date '2026-12-15');

-- Read RPC. Named list_* so it does not clash with the table under /rest/v1/.
-- STABLE so PostgREST also serves it over GET; SECURITY DEFINER with an empty search_path,
-- because it is the only door to the locked table.
create function public.list_wios_contacts()
returns table (teryt char(2), name text, complaint_url text, email text, verified_at date)
language sql
stable
security definer
set search_path = ''
as $$
  select w.teryt, w.name, w.complaint_url, w.email, w.verified_at
  from public.wios_contacts w
  order by w.teryt;
$$;

-- D-18: callable before sign-in by anon and by authenticated; nobody else through PUBLIC.
revoke all on function public.list_wios_contacts() from public, anon, authenticated;
grant execute on function public.list_wios_contacts() to anon, authenticated;
