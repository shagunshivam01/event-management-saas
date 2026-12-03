-- 003: least-privilege hardening for the audited foundation schema.
-- Historical migrations remain unchanged.

-- Remove the broad anon table grants observed in the schema dump.
revoke all privileges on table
  public.profiles,
  public.organizations,
  public.organization_members,
  public.organization_invitations
from anon;

-- Authenticated users receive only the table-level operations used by the
-- existing foundation RLS policies. Column-level UPDATE grants remain narrow.
revoke all privileges on table
  public.profiles,
  public.organizations,
  public.organization_members,
  public.organization_invitations
from authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;

grant select on public.organizations to authenticated;
grant update (name, slug) on public.organizations to authenticated;

grant select on public.organization_members to authenticated;

grant select, insert on public.organization_invitations to authenticated;

-- create_workspace is an authenticated-user operation, not an anon operation.
revoke all on function public.create_workspace(text) from public, anon;
grant execute on function public.create_workspace(text) to authenticated;

-- Trigger functions are invoked by their triggers; clients do not call them.
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.set_updated_at() from public, anon, authenticated;

-- Existing authorization helpers are callable by authenticated policy checks.
revoke all on function public.is_organization_member(uuid) from public, anon;
revoke all on function public.has_organization_role(uuid, text[]) from public, anon;
grant execute on function public.is_organization_member(uuid) to authenticated;
grant execute on function public.has_organization_role(uuid, text[]) to authenticated;

-- Tighten defaults for objects created by postgres in public. These statements
-- affect future objects only; explicit grants above handle existing objects.
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke execute on functions from public, anon, authenticated;

-- Keep the trusted backend role's existing access.
