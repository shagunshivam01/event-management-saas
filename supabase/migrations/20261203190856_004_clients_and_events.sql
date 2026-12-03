-- 004: clients and events.

create table public.clients (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 160),
  email text,
  phone text,
  company text,
  notes text,
  archived_at timestamptz,
  created_by uuid not null default auth.uid()
    references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint clients_org_id_id_key unique (organization_id, id)
);

create index clients_org_name_idx
  on public.clients (organization_id, name);
create index clients_org_email_lower_idx
  on public.clients (organization_id, lower(email))
  where email is not null;
create index clients_org_archived_idx
  on public.clients (organization_id, archived_at);

create table public.events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null
    references public.organizations(id) on delete cascade,
  client_id uuid not null,
  name text not null check (char_length(trim(name)) between 1 and 200),
  description text,
  status text not null default 'draft'
    check (status in ('draft', 'planning', 'confirmed', 'in_progress', 'completed', 'cancelled')),
  start_date date not null,
  end_date date not null,
  timezone text,
  venue_name text,
  venue_address text,
  notes text,
  created_by uuid not null default auth.uid()
    references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint events_date_order_check check (end_date >= start_date),
  constraint events_org_id_id_key unique (organization_id, id),
  constraint events_client_same_org_fkey
    foreign key (organization_id, client_id)
    references public.clients (organization_id, id)
    on delete restrict
);

create index events_org_start_date_idx
  on public.events (organization_id, start_date);
create index events_org_status_start_date_idx
  on public.events (organization_id, status, start_date);
create index events_org_client_idx
  on public.events (organization_id, client_id);

create trigger set_clients_updated_at
before update on public.clients
for each row execute function public.set_updated_at();

create trigger set_events_updated_at
before update on public.events
for each row execute function public.set_updated_at();

alter table public.clients enable row level security;
alter table public.events enable row level security;

-- Clients: all workspace members can read; only owner/admin can manage.
create policy clients_select_member
on public.clients for select to authenticated
using (public.is_organization_member(organization_id));

create policy clients_insert_admin
on public.clients for insert to authenticated
with check (
  created_by = (select auth.uid())
  and public.has_organization_role(organization_id, array['owner','admin']::text[])
);

create policy clients_update_admin
on public.clients for update to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]))
with check (public.has_organization_role(organization_id, array['owner','admin']::text[]));

create policy clients_delete_admin
on public.clients for delete to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]));

-- Event policies are finalized in 006 when assignment helpers exist.
create policy events_select_member
on public.events for select to authenticated
using (public.is_organization_member(organization_id));

create policy events_insert_admin
on public.events for insert to authenticated
with check (
  created_by = (select auth.uid())
  and public.has_organization_role(organization_id, array['owner','admin']::text[])
);

create policy events_update_admin
on public.events for update to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]))
with check (public.has_organization_role(organization_id, array['owner','admin']::text[]));

create policy events_delete_admin
on public.events for delete to authenticated
using (public.has_organization_role(organization_id, array['owner','admin']::text[]));

-- API roles only; no anon access.
revoke all on public.clients, public.events from anon, authenticated;
grant select, insert, delete on public.clients to authenticated;
grant update (name, email, phone, company, notes, archived_at)
  on public.clients to authenticated;
grant select, insert, delete on public.events to authenticated;
grant update (
  client_id, name, description, status, start_date, end_date, timezone,
  venue_name, venue_address, notes
) on public.events to authenticated;
grant all on public.clients, public.events to service_role;
