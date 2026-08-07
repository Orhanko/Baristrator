-- ============================================================================
-- Self-service account deletion: preview and transactional delete
-- ============================================================================
-- Run with:  supabase test db
--
-- Everything runs inside a transaction and is rolled back.
--
-- WARNING: `supabase test db` does NOT apply migrations. It tests whatever
-- function bodies are already loaded in the running database, so if you edited
-- a migration and did not reload it, this suite passes against the OLD code and
-- tells you nothing about your change. Reload first -- `supabase db reset`, or
-- pipe the single (idempotent) migration file through psql to keep local data.
-- See backend/README.md, "Run Database Tests (pgTAP)".

BEGIN;
SELECT plan(37);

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

-- ---------------------------------------------------------------------------
-- 10-11. The delete RPC is unreachable by ordinary clients
-- ---------------------------------------------------------------------------
SELECT ok(
  NOT has_function_privilege(
    'authenticated', 'public.delete_own_account_data(uuid)', 'EXECUTE'),
  'authenticated cannot execute delete_own_account_data'
);

SELECT ok(
  has_function_privilege(
    'service_role', 'public.delete_own_account_data(uuid)', 'EXECUTE'),
  'service_role can execute delete_own_account_data'
);

-- ---------------------------------------------------------------------------
-- 12-13. An open shift blocks its opener, but nobody else
-- ---------------------------------------------------------------------------
-- shifts_one_in_progress_per_venue permits a single in_progress shift per
-- venue, so the fixture shift assertion 5 opened at Venue A has to go before
-- this one — same venue, same opener, but now with a known id to assert on.
DELETE FROM shifts
 WHERE venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
   AND status = 'in_progress';

INSERT INTO shifts(id, venue_id, start_time, status, starting_money,
                   opened_by_user_id)
VALUES ('cccccccc-cccc-cccc-cccc-cccccccccccc',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        now(), 'in_progress', 100,
        '22222222-2222-2222-2222-222222222222');

SELECT throws_ok(
  $$SELECT public.delete_own_account_data(
      '22222222-2222-2222-2222-222222222222')$$,
  'P0001',
  'active_shift_own',
  'the employee holding an open shift is blocked'
);

SELECT lives_ok(
  $$SELECT public.delete_own_account_data(
      '12121212-1212-1212-1212-121212121212')$$,
  'a non-last manager is not blocked by another user''s open shift'
);

-- ---------------------------------------------------------------------------
-- 14-15. Deleting a non-last manager leaves the venue and its people alone
-- ---------------------------------------------------------------------------
SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  1,
  'deleting a non-last manager leaves the venue alive'
);

-- Venue A carries four active memberships by this point: mgr-a1, mgr-a2,
-- emp-a and Manager C (an ordinary employee here, added by assertion 9).
-- Removing mgr-a2 alone must leave exactly three.
SELECT is(
  (SELECT count(*)::int FROM memberships
    WHERE venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' AND active),
  3,
  'only the departing manager''s membership is removed'
);

-- ---------------------------------------------------------------------------
-- 16. Completed shifts survive the departure of the person who opened them
-- ---------------------------------------------------------------------------
-- shifts_check demands end_time > start_time strictly, and now() is frozen for
-- the whole test transaction, so the close time has to be derived from
-- start_time rather than taken from the clock.
UPDATE shifts SET status = 'completed', end_time = start_time + interval '1 hour'
 WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

SELECT public.delete_own_account_data('22222222-2222-2222-2222-222222222222');

SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
      AND opened_by_user_id IS NULL),
  1,
  'a completed shift survives with its opener cleared'
);

-- ---------------------------------------------------------------------------
-- 17-18. Any open shift blocks the sole manager, and blocks nothing else
-- ---------------------------------------------------------------------------
-- Same one-open-shift-per-venue constraint as above: assertion 7's fixture
-- shift at Venue B is replaced by an identical one with a known id.
DELETE FROM shifts
 WHERE venue_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
   AND status = 'in_progress';

INSERT INTO shifts(id, venue_id, start_time, status, starting_money,
                   opened_by_user_id)
VALUES ('dddddddd-dddd-dddd-dddd-dddddddddddd',
        'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        now(), 'in_progress', 100,
        '44444444-4444-4444-4444-444444444444');

SELECT throws_ok(
  $$SELECT public.delete_own_account_data(
      '33333333-3333-3333-3333-333333333333')$$,
  'P0001',
  'active_shift_venue',
  'the sole manager is blocked by an employee''s open shift'
);

SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  1,
  'a blocked cascade leaves the venue intact'
);

-- ---------------------------------------------------------------------------
-- 19-20. With the shift closed, the sole manager cascades the venue away
-- ---------------------------------------------------------------------------
UPDATE shifts SET status = 'completed', end_time = start_time + interval '1 hour'
 WHERE id = 'dddddddd-dddd-dddd-dddd-dddddddddddd';

CREATE TEMP TABLE b_result AS
SELECT public.delete_own_account_data(
  '33333333-3333-3333-3333-333333333333') AS r;

SELECT is(
  (SELECT r ->> 'mode' FROM b_result),
  'venue_cascade',
  'sole manager deletion reports a venue cascade'
);

SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0,
  'the venue and everything cascading from it are gone'
);

-- ---------------------------------------------------------------------------
-- 21-22. A cascade returns the venue's own users, but spares shared ones
--   Venue C already exists from assertion 8: mgr-c is its sole manager and is
--   also an ordinary employee of the surviving Venue A. It gains two employees
--   here — emp-c (Venue C only) and emp-shared (Venue C AND Venue A).
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('66666666-6666-6666-6666-666666666666', 'emp-c@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('77777777-7777-7777-7777-777777777777', 'emp-shared@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('66666666-6666-6666-6666-666666666666', 'cccccccc-cccc-cccc-cccc-cccccccccccc',
   'employee', true, 'Employee C', 'emp-c@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'cccccccc-cccc-cccc-cccc-cccccccccccc',
   'employee', true, 'Employee Shared', 'emp-shared@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee Shared', 'emp-shared@test.local');

CREATE TEMP TABLE c_result AS
SELECT public.delete_own_account_data(
  '55555555-5555-5555-5555-555555555555') AS r;

SELECT is(
  (SELECT count(*)::int
     FROM c_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = '66666666-6666-6666-6666-666666666666'),
  1,
  'an employee of the cascaded venue is returned for auth deletion'
);

SELECT is(
  (SELECT count(*)::int
     FROM c_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = '77777777-7777-7777-7777-777777777777'),
  0,
  'an employee who also belongs to a surviving venue keeps their account'
);

-- ---------------------------------------------------------------------------
-- 23-25. Fix round 1: nothing personally identifying is left behind
--   Clearing opened_by_user_id while leaving opened_by_name in place would
--   satisfy the foreign key and still leave the departing person's name in
--   plain text on a surviving venue's shifts. Same for the close-shift columns,
--   and same for the employees row, whose user_id is ON DELETE SET NULL and
--   which has no retention window to eventually clear it.
--
--   Employee D departs Venue A, which survives (mgr-a1 still manages it).
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('88888888-8888-8888-8888-888888888888', 'emp-d@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('88888888-8888-8888-8888-888888888888', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee D', 'emp-d@test.local');

INSERT INTO employees(venue_id, user_id, first_name, last_name, email, phone) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   '88888888-8888-8888-8888-888888888888',
   'Employee', 'D', 'emp-d@test.local', '+387 61 000 000');

INSERT INTO shifts(id, venue_id, start_time, end_time, status, starting_money,
                   opened_by_user_id, opened_by_name,
                   close_shift_allowed_user_id, close_shift_allowed_user_name)
VALUES ('e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        now(), now() + interval '1 hour', 'completed', 100,
        '88888888-8888-8888-8888-888888888888', 'Employee D',
        '88888888-8888-8888-8888-888888888888', 'Employee D');

SELECT public.delete_own_account_data('88888888-8888-8888-8888-888888888888');

SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1'
      AND opened_by_user_id IS NULL
      AND opened_by_name IS NULL),
  1,
  'a surviving shift keeps neither the opener''s id nor their name'
);

SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = 'e1e1e1e1-e1e1-e1e1-e1e1-e1e1e1e1e1e1'
      AND close_shift_allowed_user_id IS NULL
      AND close_shift_allowed_user_name IS NULL),
  1,
  'the close-shift permission keeps neither the user''s id nor their name'
);

-- The employees row is scrubbed in place rather than deleted (deleting it
-- would cascade through shifts to their financial rows -- see assertions
-- 29-30), so what matters is that no identifying value is left on it.
SELECT is(
  (SELECT count(*)::int FROM employees
    WHERE user_id = '88888888-8888-8888-8888-888888888888'
       OR email    = 'emp-d@test.local'
       OR phone    = '+387 61 000 000'
       OR last_name = 'D'),
  0,
  'the departing user''s employees row keeps no identifying value'
);

-- ---------------------------------------------------------------------------
-- 26-27. Fix round 1: `active` decides auth deletion, asymmetrically
--   Venue E is cascaded by its sole manager, mgr-e. Two of its members must
--   NOT come back for auth deletion, for two different reasons.
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('99999999-9999-9999-9999-999999999999', 'mgr-e@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0', 'emp-e-dormant@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('b0b0b0b0-b0b0-b0b0-b0b0-b0b0b0b0b0b0', 'emp-e-inactive@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('c0c0c0c0-c0c0-c0c0-c0c0-c0c0c0c0c0c0', 'emp-e-doomed@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('ffffffff-ffff-ffff-ffff-ffffffffffff', 'Venue E');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('99999999-9999-9999-9999-999999999999', 'ffffffff-ffff-ffff-ffff-ffffffffffff',
   'manager', true, 'Manager E', 'mgr-e@test.local'),
  -- active here, but deactivated at the surviving Venue A
  ('a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0', 'ffffffff-ffff-ffff-ffff-ffffffffffff',
   'employee', true, 'Employee Dormant', 'emp-e-dormant@test.local'),
  ('a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', false, 'Employee Dormant', 'emp-e-dormant@test.local'),
  -- deactivated here, and a member of nowhere else
  ('b0b0b0b0-b0b0-b0b0-b0b0-b0b0b0b0b0b0', 'ffffffff-ffff-ffff-ffff-ffffffffffff',
   'employee', false, 'Employee Inactive', 'emp-e-inactive@test.local'),
  -- active here and a member of nowhere else: the positive control, without
  -- which assertions 26-27 would pass against an array that is empty for
  -- three independent reasons and would prove nothing.
  ('c0c0c0c0-c0c0-c0c0-c0c0-c0c0c0c0c0c0', 'ffffffff-ffff-ffff-ffff-ffffffffffff',
   'employee', true, 'Employee Doomed', 'emp-e-doomed@test.local');

CREATE TEMP TABLE e_result AS
SELECT public.delete_own_account_data(
  '99999999-9999-9999-9999-999999999999') AS r;

-- An inactive membership at a venue that still exists is someone that venue
-- may reactivate, so it spares the account exactly as an active one would.
SELECT is(
  (SELECT count(*)::int
     FROM e_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = 'a0a0a0a0-a0a0-a0a0-a0a0-a0a0a0a0a0a0'),
  0,
  'an inactive membership at a surviving venue still spares the account'
);

-- The other direction: only active members of a destroyed venue are candidates.
SELECT is(
  (SELECT count(*)::int
     FROM e_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = 'b0b0b0b0-b0b0-b0b0-b0b0-b0b0b0b0b0b0'),
  0,
  'an inactive member of the cascaded venue is not a deletion candidate'
);

-- 28. Positive control for 26-27: the array is not simply empty.
SELECT is(
  (SELECT count(*)::int
     FROM e_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = 'c0c0c0c0-c0c0-c0c0-c0c0-c0c0c0c0c0c0'),
  1,
  'an active member of the cascaded venue with nowhere else IS deleted'
);

-- ---------------------------------------------------------------------------
-- 29-30. Fix round 2: scrubbing the employees row must not cascade
--   shifts.employee_id references employees(id) ON DELETE CASCADE, and shifts
--   cascades onward to shift_sales, shift_costs, shift_inventory_snapshots and
--   two adjustment tables. Deleting the employees row would therefore destroy
--   completed shifts and their financial records on a venue that survives.
--   Every other fixture in this file leaves employee_id NULL, so nothing here
--   exercised that path until now.
--
--   Employee F departs Venue A, which survives, leaving behind a completed
--   shift wired to their employees row and a sale recorded against it.
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('d0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0', 'emp-f@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('d0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee F', 'emp-f@test.local');

INSERT INTO employees(id, venue_id, user_id, first_name, last_name, email, phone)
VALUES ('f0f0f0f0-f0f0-f0f0-f0f0-f0f0f0f0f0f0',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'd0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0',
        'Faruk', 'Ferhatovic', 'emp-f@test.local', '+387 61 111 111');

-- The shift is wired to the employees row: this is the cascade path. It has to
-- start in_progress because validate_shift_sale() refuses a sale that does not
-- belong to an in-progress shift of the same venue; it is completed below,
-- once the sale is on it.
INSERT INTO shifts(id, venue_id, employee_id, start_time, status,
                   starting_money, opened_by_user_id, opened_by_name)
VALUES ('f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'f0f0f0f0-f0f0-f0f0-f0f0-f0f0f0f0f0f0',
        now(), 'in_progress', 250,
        'd0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0', 'Faruk Ferhatovic');

-- price must match the sale below: validate_shift_sale() rejects any other.
INSERT INTO inventory_items(id, venue_id, name, unit, current_quantity,
                            min_quantity, price)
VALUES ('f2f2f2f2-f2f2-f2f2-f2f2-f2f2f2f2f2f2',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Espresso', 'kom', 100, 10,
        2.50);

INSERT INTO shift_sales(id, shift_id, venue_id, inventory_item_id, item_name,
                        quantity, price, unit)
VALUES ('f3f3f3f3-f3f3-f3f3-f3f3-f3f3f3f3f3f3',
        'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'f2f2f2f2-f2f2-f2f2-f2f2-f2f2f2f2f2f2', 'Espresso', 3, 2.50, 'kom');

-- Close it, so the open-shift blocker does not fire on the departing user.
UPDATE shifts SET status = 'completed', end_time = start_time + interval '1 hour'
 WHERE id = 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1';

SELECT public.delete_own_account_data('d0d0d0d0-d0d0-d0d0-d0d0-d0d0d0d0d0d0');

-- 29. The venue's money records are still there, all the way down the cascade.
SELECT is(
  (SELECT count(*)::int FROM shifts s
     JOIN shift_sales ss ON ss.shift_id = s.id
    WHERE s.id = 'f1f1f1f1-f1f1-f1f1-f1f1-f1f1f1f1f1f1'
      AND s.starting_money = 250
      AND s.employee_id = 'f0f0f0f0-f0f0-f0f0-f0f0-f0f0f0f0f0f0'
      AND ss.quantity = 3
      AND ss.price = 2.50),
  1,
  'a completed shift and its sales survive, still wired to the employees row'
);

-- 30. And the row they are wired to carries nothing identifying any more.
SELECT is(
  (SELECT count(*)::int FROM employees
    WHERE id = 'f0f0f0f0-f0f0-f0f0-f0f0-f0f0f0f0f0f0'
      AND user_id IS NULL
      AND email IS NULL
      AND phone IS NULL
      AND first_name NOT IN ('Faruk')
      AND last_name NOT IN ('Ferhatovic')),
  1,
  'the surviving employees row is scrubbed of every identifying value'
);

-- ---------------------------------------------------------------------------
-- 31-37. Fix rounds 3-4: a cascade-swept member is deleted as thoroughly as
--        the caller -- both their blocking references and their personal data
--   Three columns reference auth.users with no ON DELETE clause --
--   shifts.opened_by_user_id, shifts.close_shift_allowed_user_id and
--   memberships.invited_by -- and until this round they were cleared for the
--   caller only. A member swept up by a venue cascade has no membership at a
--   surviving venue (that is what makes them a sweep candidate) but may well
--   have left rows on one: a shift they opened at a venue they were removed
--   from long ago still carries their id.
--
--   The consequence was silent and permanent. The Edge Function's admin delete
--   would fail on the foreign key, get logged, and the function would still
--   return 200 -- while this transaction had already committed and destroyed
--   the memberships a retry would need to find them by.
--
--   Venue G is cascaded by its sole manager, mgr-g. Employee G is active only
--   at Venue G, so they are swept -- and they left all three kinds of reference
--   behind on Venue A, which survives.
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('0c0c0c0c-0c0c-0c0c-0c0c-0c0c0c0c0c0c', 'mgr-g@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d', 'emp-g@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('0e0e0e0e-0e0e-0e0e-0e0e-0e0e0e0e0e0e', 'emp-g-invitee@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('0b0b0b0b-0b0b-0b0b-0b0b-0b0b0b0b0b0b', 'Venue G');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('0c0c0c0c-0c0c-0c0c-0c0c-0c0c0c0c0c0c', '0b0b0b0b-0b0b-0b0b-0b0b-0b0b0b0b0b0b',
   'manager', true, 'Manager G', 'mgr-g@test.local'),
  -- Active at Venue G and nowhere else: a sweep candidate.
  ('0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d', '0b0b0b0b-0b0b-0b0b-0b0b-0b0b0b0b0b0b',
   'employee', true, 'Employee G', 'emp-g@test.local');

-- Employee G is named as the inviter on a membership at the SURVIVING Venue A.
INSERT INTO memberships(user_id, venue_id, role, active, full_name, email,
                        invited_by) VALUES
  ('0e0e0e0e-0e0e-0e0e-0e0e-0e0e0e0e0e0e', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee G Invitee', 'emp-g-invitee@test.local',
   '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d');

-- ...left an inventory log there carrying their name...
--
-- created_by cannot be set by the INSERT: inventory_logs_set_created_by is a
-- BEFORE INSERT trigger that unconditionally overwrites it with auth.uid(),
-- which is NULL here because the role was reset to superuser above. The trigger
-- is INSERT-only, so the UPDATE below is what actually puts the id on the row.
-- Without this the fixture silently lands with created_by = NULL and the
-- assertion passes for the wrong reason -- the DELETE would match nothing and
-- the row would be gone only because it was never attributed to anyone.
INSERT INTO inventory_logs(id, venue_id, item_name, quantity, unit, action,
                           employee_name)
VALUES ('1a1a1a1a-1a1a-1a1a-1a1a-1a1a1a1a1a1a',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'Espresso', 5, 'kom', 'add', 'Employee G');

UPDATE inventory_logs SET created_by = '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d'
 WHERE id = '1a1a1a1a-1a1a-1a1a-1a1a-1a1a1a1a1a1a';

-- ...and an employees row holding their name, email and phone. employees.user_id
-- is ON DELETE SET NULL, so nothing would ever complain about this one: the auth
-- delete succeeds and quietly leaves every identifying field behind.
INSERT INTO employees(id, venue_id, user_id, first_name, last_name, email, phone)
VALUES ('1b1b1b1b-1b1b-1b1b-1b1b-1b1b1b1b1b1b',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d',
        'Goran', 'Gagula', 'emp-g@test.local', '+387 61 222 222');

-- ...and owns a completed shift there, holding both of the shifts columns.
-- Note there is deliberately NO Venue A membership for Employee G: this is the
-- person who worked there once and was removed, which is exactly the case the
-- caller-only null-out missed.
INSERT INTO shifts(id, venue_id, start_time, end_time, status, starting_money,
                   opened_by_user_id, opened_by_name,
                   close_shift_allowed_user_id, close_shift_allowed_user_name)
VALUES ('0f0f0f0f-0f0f-0f0f-0f0f-0f0f0f0f0f0f',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        now(), now() + interval '1 hour', 'completed', 100,
        '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d', 'Employee G',
        '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d', 'Employee G');

-- 31. Guards the fixture itself, not the feature. Assertion 36 below is only
-- meaningful if this log row is actually attributed to Employee G: the
-- BEFORE INSERT trigger overwrites created_by, so if the UPDATE above were ever
-- dropped or renumbered away, created_by would be NULL, the DELETE would match
-- nothing, and `count = 0` would pass for the wrong reason. Asserted before the
-- delete runs, while the attribution still exists to be checked. A comment
-- cannot fail a build; this can.
SELECT is(
  (SELECT created_by FROM inventory_logs
    WHERE id = '1a1a1a1a-1a1a-1a1a-1a1a-1a1a1a1a1a1a'),
  '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d'::uuid,
  'fixture guard: the inventory log is attributed to the swept employee'
);

CREATE TEMP TABLE g_result AS
SELECT public.delete_own_account_data(
  '0c0c0c0c-0c0c-0c0c-0c0c-0c0c0c0c0c0c') AS r;

-- 32. Positive control: Employee G really is one of the swept accounts, so the
-- three assertions below are about the sweep and not about some other path.
SELECT is(
  (SELECT count(*)::int
     FROM g_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = '0d0d0d0d-0d0d-0d0d-0d0d-0d0d0d0d0d0d'),
  1,
  'the cascade-swept employee is returned for auth deletion'
);

-- 33-34. Without these, auth.admin.deleteUser() fails on a foreign key.
SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = '0f0f0f0f-0f0f-0f0f-0f0f-0f0f0f0f0f0f'
      AND opened_by_user_id IS NULL
      AND opened_by_name IS NULL),
  1,
  'a swept member''s opener id and name are cleared on a surviving venue'
);

SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = '0f0f0f0f-0f0f-0f0f-0f0f-0f0f0f0f0f0f'
      AND close_shift_allowed_user_id IS NULL
      AND close_shift_allowed_user_name IS NULL),
  1,
  'a swept member''s close-shift id and name are cleared on a surviving venue'
);

-- 35. The third of the three NO ACTION references.
SELECT is(
  (SELECT count(*)::int FROM memberships
    WHERE user_id = '0e0e0e0e-0e0e-0e0e-0e0e-0e0e0e0e0e0e'
      AND invited_by IS NULL),
  1,
  'a swept member is cleared from invited_by on a surviving venue'
);

-- 36-37. The other half of the sweep: a swept member's data, not just their
-- foreign keys. Nothing enforces these two -- inventory_logs.created_by and
-- employees.user_id are both ON DELETE SET NULL, so the auth delete succeeds
-- either way and the name simply stays. Scrubbing the caller alone left a swept
-- member's name, email and phone sitting on a venue that outlives them, which
-- is precisely what this feature exists to prevent.
SELECT is(
  (SELECT count(*)::int FROM inventory_logs
    WHERE id = '1a1a1a1a-1a1a-1a1a-1a1a-1a1a1a1a1a1a'),
  0,
  'a swept member''s inventory log is deleted from a surviving venue'
);

SELECT is(
  (SELECT count(*)::int FROM employees
    WHERE id = '1b1b1b1b-1b1b-1b1b-1b1b-1b1b1b1b1b1b'
      AND user_id IS NULL
      AND email   IS NULL
      AND phone   IS NULL
      AND first_name NOT IN ('Goran')
      AND last_name  NOT IN ('Gagula')
      -- The row survives only as an FK target, so it must not still read as
      -- current staff to a future staff-list feature.
      AND active = false),
  1,
  'a swept member''s employees row is scrubbed on a surviving venue'
);

SELECT * FROM finish();
ROLLBACK;
