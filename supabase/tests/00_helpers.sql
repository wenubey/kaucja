-- Role impersonation helpers for every pgTAP file (D-17: no basejump).
-- pg_prove runs each file in its own psql session, so these statements run outside any
-- transaction and stay committed for the files that follow. Never run with --linked/--remote.
-- Both helpers pin an empty search_path (advisor lint 0011), so the SQL passed to them must
-- schema-qualify every name, e.g. public.points or extensions.st_makepoint.
create schema if not exists tests;

-- Runs p_sql as p_role with request.jwt.claims set, returns its SQLSTATE ('00000' on success)
-- and resets the role, so the pgTAP assertion itself always runs as postgres.
create or replace function tests.sqlstate_as(p_role text, p_sql text, p_claims jsonb default null)
returns text
language plpgsql
set search_path = ''
as $$
declare
  v_state text := '00000';
begin
  if p_role is null or p_role not in ('anon', 'authenticated') then
    raise exception 'unsupported role %', p_role;
  end if;
  perform set_config('request.jwt.claims',
                     coalesce(p_claims, jsonb_build_object('role', p_role))::text, true);
  perform set_config('role', p_role, true);
  begin
    execute p_sql;
  exception when others then
    v_state := sqlstate;
  end;
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '', true);
  return v_state;
end
$$;

-- Counts the rows p_sql returns when run as p_role, then resets the role.
create or replace function tests.count_as(p_role text, p_sql text)
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  v_count bigint;
begin
  if p_role is null or p_role not in ('anon', 'authenticated') then
    raise exception 'unsupported role %', p_role;
  end if;
  perform set_config('request.jwt.claims', jsonb_build_object('role', p_role)::text, true);
  perform set_config('role', p_role, true);
  execute 'select count(*) from (' || p_sql || ') q' into v_count;
  perform set_config('role', 'none', true);
  perform set_config('request.jwt.claims', '', true);
  return v_count;
end
$$;

begin;
select plan(5);

select has_function('tests', 'sqlstate_as', array['text', 'text', 'jsonb'],
                    'tests.sqlstate_as is installed');
select has_function('tests', 'count_as', array['text', 'text'],
                    'tests.count_as is installed');
select is(tests.sqlstate_as('anon', 'select 1'), '00000',
          'sqlstate_as returns 00000 for a statement anon may run');
select is(current_user::text, 'postgres',
          'the role is back to postgres after sqlstate_as');
select is(tests.count_as('anon', 'select 1'), 1::bigint,
          'count_as counts the rows anon sees');

select * from finish();
rollback;
