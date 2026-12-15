-- public.wios_contacts and public.list_wios_contacts() (D-18, D-19, D-21, DATA-02).
-- The 16 rows come from the developer-signed LEGAL_SOURCES.md; clients read them only through the RPC.
begin;
select plan(25);

-- Schema contract.
select has_table('public', 'wios_contacts', 'public.wios_contacts exists');
select col_is_pk('public', 'wios_contacts', 'teryt', 'teryt is the primary key of wios_contacts');
select fk_ok('public', 'wios_contacts', 'teryt', 'public', 'voivodeships', 'teryt');
select ok(coalesce((select c.relrowsecurity from pg_class c where c.oid = to_regclass('public.wios_contacts')),
                   false),
          'wios_contacts has row level security enabled');

-- Data: one signed row per voivodeship.
select is((select count(*) from public.wios_contacts), 16::bigint, 'wios_contacts holds exactly 16 rows');
select set_eq($$ select w.teryt from public.wios_contacts w $$,
              $$ select v.teryt from public.voivodeships v $$,
              'wios_contacts covers exactly the 16 voivodeship TERYT codes');
select is_empty($$ select w.teryt from public.wios_contacts w where w.complaint_url not like 'https://%' $$,
                'every complaint_url starts with https://');
select is_empty($$ select w.teryt from public.wios_contacts w
                   where w.email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[a-z]{2,}$' $$,
                'every email looks like an email address');
select is_empty($$ select w.teryt from public.wios_contacts w
                   where w.verified_at is null or w.verified_at > current_date $$,
                'every row carries a sign-off date that is not in the future');

-- Row 14, copied verbatim from LEGAL_SOURCES.md (signed off 2026-12-15).
select results_eq(
  $$ select w.name, w.complaint_url, w.email, w.verified_at from public.wios_contacts w where w.teryt = '14' $$,
  $$ values ('WIOŚ w Warszawie'::text,
             'https://www.gov.pl/web/wios-warszawa/jak-postepowac-w-przypadku-dostrzezenia-problemu-srodowiskowego'::text,
             'interwencje@warszawa.wios.gov.pl'::text,
             date '2026-12-15') $$,
  'row 14 matches the signed LEGAL_SOURCES.md row');

-- 8 impersonated statements: 4 statements x 2 roles. Each statement is well formed, so the only
-- way it can fail is a privilege error (42501).
select is(tests.sqlstate_as(x.rol, x.stmt), '42501', format('%s cannot %s', x.rol, x.label))
from (
  select r.rol, s.label, s.stmt
  from (values (1, 'anon'), (2, 'authenticated')) r(ord, rol)
  cross join (values
    (1, 'select wios_contacts', $q$select 1 from public.wios_contacts limit 1$q$),
    (2, 'insert wios_contacts', $q$insert into public.wios_contacts (teryt, name, complaint_url, email, verified_at)
                                   values ('02', 'Test', 'https://example.org/', 'test@example.org', date '2026-12-15')$q$),
    (3, 'update wios_contacts', $q$update public.wios_contacts set name = name where teryt = '02'$q$),
    (4, 'delete wios_contacts', $q$delete from public.wios_contacts where teryt = '02'$q$)
  ) s(ord, label, stmt)
  order by r.ord, s.ord
) x;

-- The read RPC (D-18: works before sign-in).
select is(tests.count_as('anon', 'select * from public.list_wios_contacts()'), 16::bigint,
          'anon reads 16 contacts through list_wios_contacts');
select is(tests.count_as('authenticated', 'select * from public.list_wios_contacts()'), 16::bigint,
          'authenticated reads 16 contacts through list_wios_contacts');
select results_eq($$ select * from public.list_wios_contacts() $$,
                  $$ select w.teryt, w.name, w.complaint_url, w.email, w.verified_at
                     from public.wios_contacts w order by w.teryt $$,
                  'list_wios_contacts returns every row, ordered by teryt');
select is((select array_agg(a.name order by a.ord)
           from pg_proc p,
                unnest(p.proargnames, p.proargmodes) with ordinality a(name, mode, ord)
           where p.oid = to_regprocedure('public.list_wios_contacts()')
             and a.mode = 't'),
          array['teryt', 'name', 'complaint_url', 'email', 'verified_at'],
          'list_wios_contacts returns the contract columns in order');
select volatility_is('public', 'list_wios_contacts', array[]::text[], 'stable',
                     'list_wios_contacts is STABLE');
select is_definer('public', 'list_wios_contacts', array[]::text[],
                  'list_wios_contacts is SECURITY DEFINER');
select ok(coalesce((select p.proconfig @> array['search_path=""']
                    from pg_proc p where p.oid = to_regprocedure('public.list_wios_contacts()')), false),
          'list_wios_contacts pins search_path=""');

select * from finish();
rollback;
