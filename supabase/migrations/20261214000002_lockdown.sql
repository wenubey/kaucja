-- Every later table, sequence and function starts with no client privileges (DATA-02, D-18).

-- Global form: the only way to drop PostgreSQL's built-in EXECUTE-to-PUBLIC on new functions.
-- A per-schema revoke cannot remove a privilege the global default grants.
alter default privileges for role postgres revoke execute on functions from public;

-- Supabase's per-schema defaults for the API roles in public ("automatically expose new tables").
alter default privileges for role postgres in schema public revoke execute on functions from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;

-- Seed helpers and staging tables live outside the exposed schemas.
create schema if not exists private;
create schema if not exists staging;
revoke all on schema private, staging from public, anon, authenticated;
