select
  tablename,
  rowsecurity
from pg_tables
where schemaname = 'public'
  and tablename in (
    'profiles',
    'organizations',
    'organization_members',
    'organization_invitations'
  );