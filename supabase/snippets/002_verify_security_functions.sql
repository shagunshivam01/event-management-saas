SELECT
    routine_name,
    security_type
FROM information_schema.routines
WHERE routine_schema = 'public'
AND routine_name IN (
    'is_organization_member',
    'has_organization_role',
    'set_updated_at'
);