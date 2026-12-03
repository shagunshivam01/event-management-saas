-- 006: assignments and hybrid event/function edit permissions.

create table public.event_assignments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  event_id uuid not null,
  user_id uuid not null,
  assigned_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  constraint event_assignments_unique unique (event_id, user_id),
  constraint event_assignments_event_same_org_fkey
    foreign key (organization_id, event_id)
    references public.events (organization_id, id) on delete cascade,
  -- RESTRICT is intentional: membership cannot be removed until assignments
  -- are explicitly removed/reassigned.
  constraint event_assignments_member_same_org_fkey
    foreign key (organization_id, user_id)
    references public.organization_members (organization_id, user_id)
    on delete restrict
);

create table public.function_assignments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  event_function_id uuid not null,
  user_id uuid not null,
  assigned_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  constraint function_assignments_unique unique (event_function_id, user_id),
  constraint function_assignments_function_same_org_fkey
    foreign key (organization_id, event_function_id)
    references public.event_functions (organization_id, id) on delete cascade,
  constraint function_assignments_member_same_org_fkey
    foreign key (organization_id, user_id)
    references public.organization_members (organization_id, user_id)
    on delete restrict
);

create index event_assignments_org_user_idx
  on public.event_assignments (organization_id, user_id);
create index event_assignments_event_idx
  on public.event_assignments (event_id);
create index function_assignments_org_user_idx
  on public.function_assignments (organization_id, user_id);
create index function_assignments_function_idx
  on public.function_assignments (event_function_id);

-- SECURITY DEFINER avoids assignment-table RLS recursion while evaluating
-- event/function update policies. auth.uid() is always the subject.
create or replace function public.is_event_assignee(
  p_organization_id uuid,
  p_event_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.event_assignments ea
    where ea.organization_id = p_organization_id
      and ea.event_id = p_event_id
      and ea.user_id = (select auth.uid())
  );
$$;

create or replace function public.is_function_assignee(
  p_organization_id uuid,
  p_event_function_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.function_assignments fa
    where fa.organization_id = p_organization_id
      and fa.event_function_id = p_event_function_id
      and fa.user_id = (select auth.uid())
  );
$$;

revoke all on function public.is_event_assignee(uuid, uuid) from public, anon;
revoke all on function public.is_function_assignee(uuid, uuid) from public, anon;
grant execute on function public.is_event_assignee(uuid, uuid) to authenticated;
grant execute on function public.is_function_assignee(uuid, uuid) to authenticated;

alter table public.event_assignments enable row level security;
alter table public.function_assignments enable row level security;

-- Every member can see assignments; only owner/admin can manage them.
create policy event_assignments_select_member
on public.event_assignments for select to authenticated
using (public.is_organization_member(organization_id));

create policy event_assignments_insert_admin
on public.event_assignments for insert to authenticated
with check (
  assigned_by = (select auth.uid())
  and public.has_organization_role(organization_id, array['owner','admin']::text[])
);

create policy event_assignments_delete_admin
on public.event_assignments for delete to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]));

create policy function_assignments_select_member
on public.function_assignments for select to authenticated
using (public.is_organization_member(organization_id));

create policy function_assignments_insert_admin
on public.function_assignments for insert to authenticated
with check (
  assigned_by = (select auth.uid())
  and public.has_organization_role(organization_id, array['owner','admin']::text[])
);

create policy function_assignments_delete_admin
on public.function_assignments for delete to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]));

-- No UPDATE policy is provided for assignment rows: replace an assignment by
-- deleting and inserting it, which keeps assigned_by immutable.

-- Final hybrid event update authorization:
drop policy events_update_admin on public.events;
create policy events_update_admin_or_assignee
on public.events for update to authenticated
using (
  public.has_organization_role(organization_id, array['owner','admin']::text[])
  or public.is_event_assignee(organization_id, id)
)
with check (
  public.has_organization_role(organization_id, array['owner','admin']::text[])
  or public.is_event_assignee(organization_id, id)
);

-- Event assignee may update every function of that event. A function assignee
-- may update only their assigned function, never the parent event/siblings.
drop policy event_functions_update_admin on public.event_functions;
create policy event_functions_update_admin_or_assignee
on public.event_functions for update to authenticated
using (
  public.has_organization_role(organization_id, array['owner','admin']::text[])
  or public.is_event_assignee(organization_id, event_id)
  or public.is_function_assignee(organization_id, id)
)
with check (
  public.has_organization_role(organization_id, array['owner','admin']::text[])
  or public.is_event_assignee(organization_id, event_id)
  or public.is_function_assignee(organization_id, id)
);

revoke all on public.event_assignments, public.function_assignments from anon, authenticated;
grant select, insert, delete on public.event_assignments to authenticated;
grant select, insert, delete on public.function_assignments to authenticated;
grant all on public.event_assignments, public.function_assignments to service_role;
