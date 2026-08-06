-- ============================================================================
-- Self-service account deletion: preview and transactional delete
-- ============================================================================
-- Run with:  supabase test db
--
-- Everything runs inside a transaction and is rolled back.

BEGIN;
SELECT plan(4);

-- ---------------------------------------------------------------------------
-- Fixtures
--   Venue A: two managers (mgr-a1, mgr-a2) + one employee (emp-a)
--   Venue B: one sole manager (mgr-b) + one employee (emp-b)
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'mgr-a1@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('12121212-1212-1212-1212-121212121212', 'mgr-a2@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('22222222-2222-2222-2222-222222222222', 'emp-a@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('33333333-3333-3333-3333-333333333333', 'mgr-b@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('44444444-4444-4444-4444-444444444444', 'emp-b@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Venue A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Venue B');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A1', 'mgr-a1@test.local'),
  ('12121212-1212-1212-1212-121212121212', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A2', 'mgr-a2@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee A', 'emp-a@test.local'),
  ('33333333-3333-3333-3333-333333333333', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'manager', true, 'Manager B', 'mgr-b@test.local'),
  ('44444444-4444-4444-4444-444444444444', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'employee', true, 'Employee B', 'emp-b@test.local');

-- ---------------------------------------------------------------------------
-- 1-2. A manager with a co-manager deletes only themselves
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims =
  '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

SELECT is(
  (public.account_deletion_preview() ->> 'mode'),
  'self',
  'manager with a co-manager deletes only themselves'
);

SELECT is(
  jsonb_array_length(public.account_deletion_preview() -> 'blockers'),
  0,
  'no blockers when no shift is open'
);

-- ---------------------------------------------------------------------------
-- 3-4. The sole manager of a venue cascades that venue
-- ---------------------------------------------------------------------------
SET LOCAL request.jwt.claims =
  '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

SELECT is(
  (public.account_deletion_preview() ->> 'mode'),
  'venue_cascade',
  'sole manager triggers a venue cascade'
);

SELECT is(
  (public.account_deletion_preview() -> 'venues' -> 0 ->> 'employee_count'),
  '1',
  'cascade preview counts the venue employees'
);

RESET ROLE;

SELECT * FROM finish();
ROLLBACK;
