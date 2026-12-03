-- ============================================================
-- 002: Foundation Security Hardening
-- ============================================================

-- 1. Secure workspace authorization helpers
-- SECURITY DEFINER allows these functions to inspect membership
-- without causing recursive RLS policy evaluation.

create or replace function public.is_organization_member(
  p_organization_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members m
    where m.organization_id = p_organization_id
      and m.user_id = (select auth.uid())
  );
$$;

create or replace function public.has_organization_role(
  p_organization_id uuid,
  p_allowed_roles text[]
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.organization_members m
    where m.organization_id = p_organization_id
      and m.user_id = (select auth.uid())
      and m.role = any(p_allowed_roles)
  );
$$;

revoke all on function public.is_organization_member(uuid)
  from public, anon;

revoke all on function public.has_organization_role(uuid, text[])
  from public, anon;

grant execute on function public.is_organization_member(uuid)
  to authenticated;

grant execute on function public.has_organization_role(uuid, text[])
  to authenticated;


-- 2. Improve organization membership policies

drop policy if exists "Users can view their own memberships"
  on public.organization_members;

create policy "Members can view organization memberships"
on public.organization_members
for select
to authenticated
using (
  user_id = (select auth.uid())
  or public.has_organization_role(
    organization_id,
    array['owner', 'admin']::text[]
  )
);


-- 3. Harden organization policies

drop policy if exists "Members can view organizations"
  on public.organizations;

create policy "Members can view organizations"
on public.organizations
for select
to authenticated
using (
  public.is_organization_member(id)
);

drop policy if exists "Owners and admins can update organizations"
  on public.organizations;

create policy "Owners and admins can update organizations"
on public.organizations
for update
to authenticated
using (
  public.has_organization_role(
    id,
    array['owner', 'admin']::text[]
  )
)
with check (
  public.has_organization_role(
    id,
    array['owner', 'admin']::text[]
  )
);


-- 4. Restrict mutable columns

-- Users may only edit their own profile details.
revoke update on public.profiles from authenticated;

grant update (full_name, avatar_url)
on public.profiles to authenticated;

-- Workspace admins may edit workspace name and slug.
-- created_by and created_at remain protected.
revoke update on public.organizations from authenticated;

grant update (name, slug)
on public.organizations to authenticated;


-- 5. Improve invitation policies

drop policy if exists "Admins can view invitations"
  on public.organization_invitations;

create policy "Admins can view invitations"
on public.organization_invitations
for select
to authenticated
using (
  public.has_organization_role(
    organization_id,
    array['owner', 'admin']::text[]
  )
);

drop policy if exists "Admins can create invitations"
  on public.organization_invitations;

create policy "Admins can create invitations"
on public.organization_invitations
for insert
to authenticated
with check (
  invited_by = (select auth.uid())
  and role in ('admin', 'member')
  and public.has_organization_role(
    organization_id,
    array['owner', 'admin']::text[]
  )
);

-- No direct update/delete policies are granted for invitations.
-- Invitation acceptance/revocation will use controlled server-side
-- operations in the invitation workflow.


-- 6. Additional indexes

create index if not exists organization_members_org_role_idx
on public.organization_members(organization_id, role);

create index if not exists organization_invitations_org_status_idx
on public.organization_invitations(organization_id, status);

create index if not exists organization_invitations_email_lower_idx
on public.organization_invitations(lower(email));


-- 7. Automatic updated_at maintenance

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger set_profiles_updated_at
before update on public.profiles
for each row
execute function public.set_updated_at();

create trigger set_organizations_updated_at
before update on public.organizations
for each row
execute function public.set_updated_at();


-- ============================================================
-- END: Foundation Security Hardening
-- ============================================================
