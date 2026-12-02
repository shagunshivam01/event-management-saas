-- ==========================================
-- 001: Foundation - Authentication + Workspace
-- ==========================================

create extension if not exists pgcrypto;

-- 1. User profiles
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Organizations / workspaces
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 2 and 100),
  slug text not null unique,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 3. Organization membership
create table public.organization_members (
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  user_id uuid not null
    references auth.users(id) on delete cascade,
  role text not null default 'member'
    check (role in ('owner', 'admin', 'member')),
  joined_at timestamptz not null default now(),

  primary key (organization_id, user_id)
);

create index organization_members_user_id_idx
  on public.organization_members(user_id);

-- 4. Organization invitations
create table public.organization_invitations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  email text not null,
  role text not null default 'member'
    check (role in ('admin', 'member')),
  invited_by uuid not null references auth.users(id),
  token_hash text not null unique,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'expired', 'revoked')),
  expires_at timestamptz not null default (now() + interval '7 days'),
  created_at timestamptz not null default now()
);

create index organization_invitations_org_idx
  on public.organization_invitations(organization_id);

-- ==========================================
-- Create profile automatically on signup
-- ==========================================

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, avatar_url)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.raw_user_meta_data ->> 'avatar_url'
  );

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ==========================================
-- Secure workspace creation
-- Creates organization + owner membership
-- ==========================================

create or replace function public.create_workspace(
  workspace_name text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_org_id uuid;
  new_slug text;
  current_user_id uuid;
begin
  current_user_id := auth.uid();

  if current_user_id is null then
    raise exception 'You must be logged in';
  end if;

  if workspace_name is null
     or char_length(trim(workspace_name)) < 2
     or char_length(trim(workspace_name)) > 100 then
    raise exception 'Workspace name must be between 2 and 100 characters';
  end if;

  new_slug := trim(both '-' from
    regexp_replace(
      lower(trim(workspace_name)),
      '[^a-z0-9]+',
      '-',
      'g'
    )
  );

  if new_slug = '' then
    new_slug := 'workspace';
  end if;

  -- Add a random suffix to avoid slug collisions
  new_slug := new_slug || '-' || substr(gen_random_uuid()::text, 1, 8);

  insert into public.organizations (
    name,
    slug,
    created_by
  )
  values (
    trim(workspace_name),
    new_slug,
    current_user_id
  )
  returning id into new_org_id;

  insert into public.organization_members (
    organization_id,
    user_id,
    role
  )
  values (
    new_org_id,
    current_user_id,
    'owner'
  );

  return new_org_id;
end;
$$;

revoke all on function public.create_workspace(text) from public;
grant execute on function public.create_workspace(text) to authenticated;

-- ==========================================
-- Enable Row Level Security
-- ==========================================

alter table public.profiles enable row level security;
alter table public.organizations enable row level security;
alter table public.organization_members enable row level security;
alter table public.organization_invitations enable row level security;

-- Profiles: users can view and update their own profile
create policy "Users can view own profile"
on public.profiles for select
to authenticated
using (id = (select auth.uid()));

create policy "Users can update own profile"
on public.profiles for update
to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

-- Organizations: members can view their workspaces
create policy "Members can view organizations"
on public.organizations for select
to authenticated
using (
  exists (
    select 1
    from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
  )
);

-- Owners and admins can update organization details
create policy "Owners and admins can update organizations"
on public.organizations for update
to authenticated
using (
  exists (
    select 1
    from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
      and m.role in ('owner', 'admin')
  )
)
with check (
  exists (
    select 1
    from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
      and m.role in ('owner', 'admin')
  )
);

-- Invitations: owners and admins can view invitations
create policy "Admins can view invitations"
on public.organization_invitations for select
to authenticated
using (
  exists (
    select 1
    from public.organization_members m
    where m.organization_id = organization_invitations.organization_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner', 'admin')
  )
);

-- Owners and admins can create invitations
create policy "Admins can create invitations"
on public.organization_invitations for insert
to authenticated
with check (
  invited_by = (select auth.uid())
  and exists (
    select 1
    from public.organization_members m
    where m.organization_id = organization_invitations.organization_id
      and m.user_id = (select auth.uid())
      and m.role in ('owner', 'admin')
  )
);

-- Users can view thier memberships
create policy "Users can view their own memberships"
on public.organization_members
for select
to authenticated
using (user_id = (select auth.uid()));