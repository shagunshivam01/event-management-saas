-- 005: event functions (operational schedule items).

create table public.event_functions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  event_id uuid not null,
  name text not null check (char_length(trim(name)) between 1 and 160),
  description text,
  status text not null default 'planning'
    check (status in ('planning', 'confirmed', 'completed', 'cancelled')),
  starts_at timestamptz,
  ends_at timestamptz,
  location text,
  notes text,
  created_by uuid not null default auth.uid()
    references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_functions_time_order_check
    check (
      (starts_at is null and ends_at is null)
      or (starts_at is not null and ends_at is not null and ends_at > starts_at)
    ),
  constraint event_functions_org_id_id_key unique (organization_id, id),
  constraint event_functions_event_same_org_fkey
    foreign key (organization_id, event_id)
    references public.events (organization_id, id)
    on delete cascade
);

create index event_functions_org_event_idx
  on public.event_functions (organization_id, event_id);
create index event_functions_org_starts_at_idx
  on public.event_functions (organization_id, starts_at);
create index event_functions_event_status_idx
  on public.event_functions (event_id, status);

create trigger set_event_functions_updated_at
before update on public.event_functions
for each row execute function public.set_updated_at();

alter table public.event_functions enable row level security;

create policy event_functions_select_member
on public.event_functions for select to authenticated
using (public.is_organization_member(organization_id));

create policy event_functions_insert_admin
on public.event_functions for insert to authenticated
with check (
  created_by = (select auth.uid())
  and public.has_organization_role(organization_id, array['owner','admin']::text[])
);

create policy event_functions_update_admin
on public.event_functions for update to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]))
with check (public.has_organization_role(organization_id, array['owner','admin']::text[]));

create policy event_functions_delete_admin
on public.event_functions for delete to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]));

revoke all on public.event_functions from anon, authenticated;
grant select, insert, delete on public.event_functions to authenticated;
grant update (
  name, description, status, starts_at, ends_at, location, notes
) on public.event_functions to authenticated;
grant all on public.event_functions to service_role;
