BEGIN;

SET LOCAL ROLE authenticated;

SELECT set_config(
  'request.jwt.claim.sub',
  'a40590ca-d05c-43b0-b0a1-b1aa61d902e1',
  true
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"a40590ca-d05c-43b0-b0a1-b1aa61d902e1","role":"authenticated","aud":"authenticated"}',
  true
);

SELECT *
FROM public.organizations;

ROLLBACK;