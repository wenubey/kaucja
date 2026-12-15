-- Security model (DATA-02, D-18): RLS everywhere, no client privileges on any relation,
-- no USAGE on private or staging, only whitelisted RPCs executable, and direct table access
-- refused for anon and authenticated (42501 = insufficient_privilege).
begin;
select plan(30);

select is_empty($$ select c.relname from pg_class c
                   join pg_namespace n on n.oid = c.relnamespace
                   where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity $$,
                'every public table has row level security enabled');

-- pg_class + has_*_privilege, not information_schema (it filters by role membership).
select is_empty($$ select n.nspname, c.relname, r.rol
                   from pg_class c
                   join pg_namespace n on n.oid = c.relnamespace
                   cross join (values ('anon'), ('authenticated')) r(rol)
                   where n.nspname in ('public', 'private', 'staging')
                     and c.relkind in ('r', 'p', 'v', 'm', 'f')
                     and has_table_privilege(r.rol, c.oid,
                           'select, insert, update, delete, truncate, references, trigger, maintain') $$,
                'anon and authenticated hold no privilege on any table or view in public, private or staging');
select is_empty($$ select n.nspname, c.relname, r.rol
                   from pg_class c
                   join pg_namespace n on n.oid = c.relnamespace
                   cross join (values ('anon'), ('authenticated')) r(rol)
                   where n.nspname in ('public', 'private', 'staging')
                     and c.relkind = 'S'
                     and has_sequence_privilege(r.rol, c.oid, 'usage, select, update') $$,
                'anon and authenticated hold no privilege on any sequence in public, private or staging');

-- A missing schema shows up as a row too, so this also fails until the schemas exist.
select is_empty($$ select s.nsp, r.rol
                   from (values ('private'), ('staging'), ('tests')) s(nsp)
                   cross join (values ('anon'), ('authenticated')) r(rol)
                   where to_regnamespace(s.nsp) is null
                      or has_schema_privilege(r.rol, to_regnamespace(s.nsp)::oid, 'usage, create') $$,
                'anon and authenticated have no USAGE or CREATE on private, staging or tests');

-- Trigger and event-trigger functions are not callable as RPC (the hosted project also carries
-- Supabase's own public.rls_auto_enable event trigger), so the RPC rules skip them.
select is_empty($$ select p.oid::regprocedure::text, r.rol
                   from pg_proc p
                   join pg_namespace n on n.oid = p.pronamespace
                   cross join (values ('anon'), ('authenticated')) r(rol)
                   where n.nspname = 'public'
                     and p.prorettype not in ('trigger'::regtype, 'event_trigger'::regtype)
                     and p.proname not in ('nearby_points', 'list_wios_contacts')
                     and has_function_privilege(r.rol, p.oid, 'execute') $$,
                'anon and authenticated may execute no public function outside the RPC whitelist');
select is_empty($$ select p.oid::regprocedure::text
                   from pg_proc p
                   join pg_namespace n on n.oid = p.pronamespace
                   where n.nspname = 'public'
                     and p.prorettype not in ('trigger'::regtype, 'event_trigger'::regtype)
                     and (not p.prosecdef
                          or not coalesce(p.proconfig, '{}') @> array['search_path=""']) $$,
                'every public function is SECURITY DEFINER with search_path=""');

-- 24 impersonated statements: 3 tables x 4 statements x 2 roles. Each statement is well formed,
-- so the only way it can fail is a privilege error.
select is(tests.sqlstate_as(x.rol, x.stmt), '42501', format('%s cannot %s', x.rol, x.label))
from (
  select r.rol, s.label, s.stmt
  from (values (1, 'anon'), (2, 'authenticated')) r(ord, rol)
  cross join (values
    (1, 'select points', $q$select 1 from public.points limit 1$q$),
    (2, 'insert points', $q$insert into public.points (chain, source, location, voivodeship)
                            values ('lidl', 'user', 'SRID=4326;POINT(21.0122 52.2297)', '14')$q$),
    (3, 'update points', $q$update public.points set name = name where id = 0$q$),
    (4, 'delete points', $q$delete from public.points where id = 0$q$),
    (5, 'select chains', $q$select 1 from public.chains limit 1$q$),
    (6, 'insert chains', $q$insert into public.chains (code, display_name) values ('test_chain', 'Test')$q$),
    (7, 'update chains', $q$update public.chains set display_name = display_name where code = 'test_chain'$q$),
    (8, 'delete chains', $q$delete from public.chains where code = 'test_chain'$q$),
    (9, 'select voivodeships', $q$select 1 from public.voivodeships limit 1$q$),
    (10, 'insert voivodeships', $q$insert into public.voivodeships (teryt, name) values ('02', 'test')$q$),
    (11, 'update voivodeships', $q$update public.voivodeships set name = name where teryt = '02'$q$),
    (12, 'delete voivodeships', $q$delete from public.voivodeships where teryt = '02'$q$)
  ) s(ord, label, stmt)
  order by r.ord, s.ord
) x;

select * from finish();
rollback;
