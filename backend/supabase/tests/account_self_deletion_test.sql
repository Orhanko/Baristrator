-- ============================================================================
-- Self-service account deletion: preview and transactional delete
-- ============================================================================
-- Run with:  supabase test db
--
-- Everything runs inside a transaction and is rolled back.

BEGIN;
SELECT plan(9);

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

-- ---------------------------------------------------------------------------
-- 5-9. Fix round 1: blocker branches and the LEFT JOIN LATERAL regression
--   guard, added on review. None of the fixtures/assertions above are
--   touched; everything below is additive.
--
--   New fixtures:
--     Venue A gains an in_progress shift opened by Employee A (own-shift
--       blocker; Venue A still has two managers, so it doesn't cascade).
--     Venue B gains an in_progress shift opened by Employee B (venue-shift
--       blocker on the sole manager, mgr-b).
--     Venue C: a new sole-manager venue with no shift ever opened there
--       (LEFT JOIN LATERAL regression guard), owned by a new user, Manager C,
--       who is also an ordinary employee of Venue A (multi-venue caller).
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('55555555-5555-5555-5555-555555555555', 'mgr-c@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'Venue C');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('55555555-5555-5555-5555-555555555555', 'cccccccc-cccc-cccc-cccc-cccccccccccc',
   'manager', true, 'Manager C', 'mgr-c@test.local'),
  ('55555555-5555-5555-5555-555555555555', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Manager C', 'mgr-c@test.local');

INSERT INTO shifts(venue_id, start_time, status, opened_by_user_id) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', now(), 'in_progress',
   '22222222-2222-2222-2222-222222222222'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', now(), 'in_progress',
   '44444444-4444-4444-4444-444444444444');

-- 5. Employee A's own open shift blocks them, and only them (Venue A survives).
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims =
  '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT is(
  public.account_deletion_preview() -> 'blockers',
  jsonb_build_array(jsonb_build_object(
    'code', 'active_shift_own',
    'venue_name', 'Venue A'
  )),
  'employee with their own open shift gets exactly one active_shift_own blocker'
);

-- 6. jsonb_strip_nulls actually removed the key, not just nulled its value.
SELECT ok(
  NOT ((public.account_deletion_preview() -> 'blockers' -> 0) ? 'shift_holder'),
  'active_shift_own blocker carries no shift_holder key at all'
);

-- 7. Venue B's open shift blocks its sole manager and names the real holder.
SET LOCAL request.jwt.claims =
  '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

SELECT is(
  public.account_deletion_preview() -> 'blockers',
  jsonb_build_array(jsonb_build_object(
    'code', 'active_shift_venue',
    'venue_name', 'Venue B',
    'shift_holder', 'Employee B'
  )),
  'sole manager''s active_shift_venue blocker names the actual shift holder'
);

-- 8-9. Manager C solely manages Venue C (no shift ever opened there) and is
--   merely an employee of Venue A.
SET LOCAL request.jwt.claims =
  '{"sub":"55555555-5555-5555-5555-555555555555","role":"authenticated"}';

-- 8. LEFT JOIN LATERAL regression guard: a venue with zero open shifts must
--   still surface in the cascade preview. A CROSS JOIN LATERAL here would
--   silently drop Venue C the moment the shift-lookup subquery returns no
--   row, and this assertion would fail instead of quietly rotting.
SELECT is(
  public.account_deletion_preview() -> 'venues',
  jsonb_build_array(jsonb_build_object(
    'id', 'cccccccc-cccc-cccc-cccc-cccccccccccc',
    'name', 'Venue C',
    'employee_count', 0
  )),
  'a clean venue with no open shift still appears in the cascade preview'
);

-- 9. Being a mere employee of Venue A must not leak Venue A into the
--   cascade — only the venue Manager C solely manages appears.
SELECT is(
  jsonb_array_length(public.account_deletion_preview() -> 'venues'),
  1,
  'multi-venue caller cascades only the venue they solely manage'
);

RESET ROLE;

SELECT * FROM finish();
ROLLBACK;
