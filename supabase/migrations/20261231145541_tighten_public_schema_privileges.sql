-- Tighten public-schema table and function privileges for the Guitar Academy API.
-- RLS remains the row-level authorization boundary; these grants remove dangerous
-- table-level capabilities such as TRUNCATE that RLS cannot restrict.

begin;

revoke all privileges on table public.profiles, public.user_progress
  from anon, authenticated;

-- Public profiles remain readable only where the existing RLS SELECT policy
-- permits visibility='public'. Authenticated users can edit only their own row
-- under the existing owner-scoped UPDATE policy.
grant select on table public.profiles to anon;
grant select, update on table public.profiles to authenticated;

-- Cloud progress remains available to signed-in users, with row ownership
-- enforced by the existing SELECT/INSERT/UPDATE RLS policies.
grant select, insert, update on table public.user_progress to authenticated;

-- These public-schema functions are trigger-only, not client RPC endpoints.
revoke all privileges on function public.set_updated_at() from public, anon, authenticated;
revoke all privileges on function public.create_profile_for_new_user() from public, anon, authenticated;

-- Prevent future tables and functions created by postgres in public from
-- automatically becoming callable/readable by API roles.
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke execute on functions from public;

commit;
