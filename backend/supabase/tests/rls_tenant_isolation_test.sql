-- ============================================================================
-- RLS regression suite: tenant isolation and role separation
-- ============================================================================
-- Run with:  supabase test db
--
-- These assertions encode the invariants that the 2026-08 security work
-- established. The original cross-tenant hole (a memberships INSERT policy
-- with the venue check removed, "delegated to the Flutter client") would have
-- been caught by test 3 below on the day it shipped.
--
-- Everything runs inside a transaction and is rolled back.

BEGIN;
SELECT plan(19);

-- ---------------------------------------------------------------------------
-- Fixtures: two venues, a manager + employee in A, nothing in B
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'mgr-a@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('22222222-2222-2222-2222-222222222222', 'emp-a@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('99999999-9999-9999-9999-999999999999', 'outsider@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Venue A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Venue B');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A', 'mgr-a@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee A', 'emp-a@test.local');

INSERT INTO inventory_items(id, venue_id, name, unit, current_quantity, price, inventory_type, location) VALUES
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Item A', 'pcs', 100, 3.00, 'sellable', 'bar'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'Item B', 'pcs', 100, 5.00, 'sellable', 'bar');

INSERT INTO employees(id, venue_id, first_name, last_name) VALUES
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'E', 'B');

INSERT INTO shifts(id, venue_id, employee_id, start_time, status, starting_money) VALUES
  ('ffffffff-ffff-ffff-ffff-ffffffffffff', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', now(), 'in_progress', 100);

INSERT INTO shift_costs(shift_id, venue_id, type, amount) VALUES
  ('ffffffff-ffff-ffff-ffff-ffffffffffff', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'withdrawal', 10);

INSERT INTO stock_warning_thresholds(venue_id, unit, low_stock_min, low_stock_max) VALUES
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'pcs', 1, 5);

-- ---------------------------------------------------------------------------
-- 1-2. RLS is enabled where it must be
-- ---------------------------------------------------------------------------
SELECT ok(
  (SELECT relrowsecurity FROM pg_class WHERE relname = 'shift_costs'),
  'shift_costs has RLS enabled'
);

SELECT ok(
  (SELECT bool_and(relrowsecurity) FROM pg_class
   WHERE relname IN ('memberships','venues','inventory_items','shifts',
                     'shift_sales','shift_costs','stock_warning_thresholds',
                     'inventory_logs','inventory_serving_options')),
  'all tenant tables have RLS enabled'
);

-- ---------------------------------------------------------------------------
-- 3. Anonymous access leaks nothing
-- ---------------------------------------------------------------------------
SET LOCAL ROLE anon;
SET LOCAL request.jwt.claims = '';

SELECT is(
  (SELECT count(*)::int FROM memberships WHERE role = 'manager'),
  0,
  'anon cannot read manager memberships (no cross-tenant PII leak)'
);

SELECT is((SELECT count(*)::int FROM venues), 0, 'anon cannot list venues');
SELECT is((SELECT count(*)::int FROM shift_costs), 0, 'anon cannot read shift_costs');
SELECT is((SELECT count(*)::int FROM inventory_items), 0, 'anon cannot read inventory');

RESET ROLE;

-- ---------------------------------------------------------------------------
-- 4. An employee of venue A is fully isolated from venue B
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}';

SELECT is(
  (SELECT count(*)::int FROM inventory_items WHERE venue_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0, 'employee cannot read another venue''s inventory');

SELECT is(
  (SELECT count(*)::int FROM shift_costs WHERE venue_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0, 'employee cannot read another venue''s cash ledger');

SELECT is(
  (SELECT count(*)::int FROM stock_warning_thresholds WHERE venue_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0, 'employee cannot read another venue''s thresholds');

SELECT throws_ok(
  $$INSERT INTO memberships(user_id, venue_id, role, active)
    VALUES ('22222222-2222-2222-2222-222222222222',
            'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'employee', true)$$,
  '42501',
  NULL,
  'employee cannot join another venue (privilege escalation blocked)'
);

SELECT throws_ok(
  $$INSERT INTO shift_costs(shift_id, venue_id, type, amount)
    VALUES ('ffffffff-ffff-ffff-ffff-ffffffffffff',
            'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'withdrawal', 5)$$,
  '42501',
  NULL,
  'employee cannot write to another venue''s cash ledger'
);

SELECT throws_ok(
  $$INSERT INTO stock_warning_thresholds(venue_id, unit, low_stock_min, low_stock_max)
    VALUES ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'L', 1, 2)$$,
  '42501',
  NULL,
  'employee cannot write another venue''s thresholds'
);

-- ---------------------------------------------------------------------------
-- 5. Role separation inside the employee's OWN venue
-- ---------------------------------------------------------------------------
SELECT lives_ok(
  $$UPDATE inventory_items SET current_quantity = 99
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'$$,
  'employee CAN adjust stock quantity in their own venue (sell/restock path)'
);

SELECT throws_ok(
  $$UPDATE inventory_items SET price = 0.01
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'$$,
  NULL,
  NULL,
  'employee cannot change item prices'
);

-- RLS filters DELETE silently rather than raising, so assert the row survives.
DELETE FROM inventory_items WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

SELECT is(
  (SELECT count(*)::int FROM inventory_items
   WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  1,
  'employee cannot delete inventory items'
);

RESET ROLE;

-- ---------------------------------------------------------------------------
-- 6. An outsider (member of no venue) is denied by the money RPC
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"99999999-9999-9999-9999-999999999999","role":"authenticated"}';

SELECT throws_ok(
  $$SELECT public.update_shift_starting_money(
      'ffffffff-ffff-ffff-ffff-ffffffffffff',
      'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 999, 'hax', 'Hacker')$$,
  NULL,
  NULL,
  'non-member cannot rewrite starting money (NULL-opener bypass closed)'
);

RESET ROLE;

-- ---------------------------------------------------------------------------
-- 7. Structural invariants
-- ---------------------------------------------------------------------------
SELECT throws_ok(
  $$INSERT INTO shifts(venue_id, employee_id, start_time, status)
    VALUES ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', now(), 'in_progress')$$,
  '23505',
  NULL,
  'a venue cannot have two in_progress shifts'
);

SELECT throws_ok(
  $$INSERT INTO memberships(user_id, venue_id, role)
    VALUES ('99999999-9999-9999-9999-999999999999',
            'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Manager')$$,
  '23514',
  NULL,
  'a typo''d role is rejected by the CHECK constraint'
);

SELECT is(
  (SELECT data_type FROM information_schema.columns
   WHERE table_name = 'shift_costs' AND column_name = 'amount'),
  'numeric',
  'money is stored as exact numeric, never floating point'
);

SELECT * FROM finish();
ROLLBACK;
