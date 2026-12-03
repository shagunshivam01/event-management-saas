select
  table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in (
    'profiles',
    'organizations',
    'organization_members',
    'organization_invitations'
  )
order by table_name;