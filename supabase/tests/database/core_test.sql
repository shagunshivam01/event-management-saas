begin;

create extension if not exists pgtap with schema extensions;
select plan(18);

-- Four independent users: owner, admin, ordinary member, and another tenant's owner.
insert into auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
  ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','p3-owner@example.test','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','p3-admin@example.test','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000003','authenticated','authenticated','p3-member@example.test','',now(),'{}','{}',now(),now()),
  ('20000000-0000-4000-8000-000000000001','authenticated','authenticated','p3-other@example.test','',now(),'{}','{}',now(),now())
on conflict (id) do nothing;

insert into public.organizations (id, name, slug, created_by) values
  ('30000000-0000-4000-8000-000000000001','Tenant One','tenant-one-p3','10000000-0000-4000-8000-000000000001'),
  ('30000000-0000-4000-8000-000000000002','Tenant Two','tenant-two-p3','20000000-0000-4000-8000-000000000001')
on conflict (id) do nothing;

insert into public.organization_members (organization_id,user_id,role) values
  ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000001','owner'),
  ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000002','admin'),
  ('30000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','member'),
  ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000001','owner')
on conflict do nothing;

insert into public.clients (id,organization_id,name,created_by) values
  ('40000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','Client A','10000000-0000-4000-8000-000000000001'),
  ('40000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000002','Client B','20000000-0000-4000-8000-000000000001');

insert into public.events (id,organization_id,client_id,name,start_date,end_date,created_by) values
  ('50000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001','Event A','2027-01-10','2027-01-10','10000000-0000-4000-8000-000000000001'),
  ('50000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001','Event B','2027-01-11','2027-01-11','10000000-0000-4000-8000-000000000001');

insert into public.event_functions (id,organization_id,event_id,name,created_by) values
  ('60000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','Function A','10000000-0000-4000-8000-000000000001'),
  ('60000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','Function B','10000000-0000-4000-8000-000000000001');

insert into public.event_assignments (organization_id,event_id,user_id,assigned_by) values
  ('30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','10000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001');

insert into public.function_assignments (organization_id,event_function_id,user_id,assigned_by) values
  ('30000000-0000-4000-8000-000000000001','60000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000003','10000000-0000-4000-8000-000000000001');

-- Member: can read tenant data, cannot manage clients, can update assigned event
-- and its functions; function-only assignment scoping is tested below by removing
-- the event assignment temporarily.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claim.role','authenticated',true);
set local role authenticated;

select is((select count(*)::int from public.clients where organization_id='30000000-0000-4000-8000-000000000001'),1,'member can read workspace clients');
select is((select count(*)::int from public.events where organization_id='30000000-0000-4000-8000-000000000001'),2,'member can read all workspace events');
select is((select count(*)::int from public.clients where organization_id='30000000-0000-4000-8000-000000000002'),0,'member cannot read another tenant clients');
select throws_ok($$insert into public.clients (organization_id,name) values ('30000000-0000-4000-8000-000000000001','Blocked')$$, '42501', null, 'member cannot create clients');
select lives_ok($test$
  do $$
  declare affected_rows integer;
  begin
    update public.events
    set description='unassigned edit'
    where id='50000000-0000-4000-8000-000000000002';

    get diagnostics affected_rows = row_count;

    if affected_rows <> 0 then
      raise exception 'unassigned member updated an event';
    end if;
  end
  $$;
$test$, 'unassigned member cannot edit event');
select lives_ok($$update public.events set description='member edit' where id='50000000-0000-4000-8000-000000000001'$$,'assigned member can update assigned event');
select lives_ok($$update public.event_functions set notes='event assignee edit' where event_id='50000000-0000-4000-8000-000000000001'$$,'event assignee can update functions under event');
select throws_ok($$insert into public.event_assignments (organization_id,event_id,user_id) values ('30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000002','10000000-0000-4000-8000-000000000003')$$, '42501', null, 'member cannot self-assign');

-- Remove only the event assignment as the test fixture owner. The member
-- remains assigned to Function B and must not gain parent/sibling edit access.
reset role;
delete from public.event_assignments
where event_id='50000000-0000-4000-8000-000000000001'
  and user_id='10000000-0000-4000-8000-000000000003';
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
set local role authenticated;
select lives_ok($test$
  do $$
  declare affected_rows integer;
  begin
    update public.events
    set description='must fail'
    where id='50000000-0000-4000-8000-000000000001';

    get diagnostics affected_rows = row_count;

    if affected_rows <> 0 then
      raise exception 'function assignee updated the parent event';
    end if;
  end
  $$;
$test$, 'function assignee cannot edit parent event');
select lives_ok($$update public.event_functions set notes='function-only edit' where id='60000000-0000-4000-8000-000000000002'$$,'function assignee can edit assigned function');
select lives_ok($test$
  do $$
  declare affected_rows integer;
  begin
    update public.event_functions
    set notes='sibling forbidden'
    where id='60000000-0000-4000-8000-000000000001';

    get diagnostics affected_rows = row_count;

    if affected_rows <> 0 then
      raise exception 'function assignee updated a sibling function';
    end if;
  end
  $$;
$test$, 'function assignee cannot edit sibling function');

-- Tenant references and required client relationship are enforced by constraints.
reset role;
select throws_ok($$insert into public.events (organization_id,client_id,name,start_date,end_date,created_by) values ('30000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000002','Cross tenant','2027-02-01','2027-02-01','10000000-0000-4000-8000-000000000001')$$, '23503', null, 'event cannot reference another tenant client');
select throws_ok($$insert into public.events (organization_id,name,start_date,end_date,created_by) values ('30000000-0000-4000-8000-000000000001','Missing client','2027-02-01','2027-02-01','10000000-0000-4000-8000-000000000001')$$, '23502', null, 'event requires a client');
select lives_ok($$insert into public.event_functions (organization_id,event_id,name,created_by) values ('30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','Unscheduled','10000000-0000-4000-8000-000000000001')$$,'function may be created without schedule');
select throws_ok($$insert into public.event_functions (organization_id,event_id,name,starts_at,ends_at,created_by) values ('30000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','Bad time','2027-02-01 12:00+00','2027-02-01 11:00+00','10000000-0000-4000-8000-000000000001')$$, '23514', null, 'function end must be after start');

-- Owner/admin management and restricted membership removal.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
set local role authenticated;
select lives_ok($$insert into public.clients (organization_id,name) values ('30000000-0000-4000-8000-000000000001','Admin client')$$,'admin can create client');
select throws_ok($$delete from public.organization_members where organization_id='30000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000003'$$, '42501', null, 'admin cannot directly remove member');
reset role;

-- FK RESTRICT remains effective for trusted/admin removal after assignment
-- management has explicitly removed the assignment rows.
select throws_ok($$delete from public.organization_members where organization_id='30000000-0000-4000-8000-000000000001' and user_id='10000000-0000-4000-8000-000000000003'$$, '23503', null, 'membership removal is blocked while function assignment exists');

select * from finish();
rollback;
