-- ============================================================================
-- Shift snapshot regression suite: atomicity, scope, and safe repair
-- ============================================================================
-- Run with:  supabase test db
--
-- Guards the fix for: "Nema početnog snapshota za ovaj artikl" appearing for an
-- item that WAS on the bar when the shift opened.
--
-- The old client wrote the shift row, then looped one round-trip per item to
-- write its start snapshot. A single failed round-trip left a committed,
-- in_progress shift carrying a partial opening snapshot — undetectable
-- afterwards, because getActiveShift only checks status.
--
-- Tests 1-3 pin the property that makes that impossible: opening a shift and
-- photographing the bar is one atomic statement.
--
-- Tests 9-10 pin the property that matters most for data safety: the repair
-- path backfills ONLY where the opening quantity is provable, and never
-- estimates one. A fabricated baseline would not be a cosmetic bug — the
-- correction dialog applies (entered - recorded_start) as a delta to live
-- stock, so a wrong baseline silently moves real inventory.
--
-- Everything runs inside a transaction and is rolled back.

BEGIN;
SELECT plan(13);

-- ---------------------------------------------------------------------------
-- Fixtures: venue A with a manager; venue B with nobody the manager can reach.
-- Bar sellables are the only items that should ever be photographed.
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'mgr-a@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('99999999-9999-9999-9999-999999999999', 'outsider@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Venue A');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A', 'mgr-a@test.local');

-- Everything here predates the shift by 10 minutes. This matters: now() is the
-- TRANSACTION timestamp, so without explicit backdating every row in this file
-- would share one instant and "before/after the shift opened" could not be
-- expressed at all. (An earlier version of this test got that wrong and
-- silently asserted nothing.)
INSERT INTO inventory_items(
  id, venue_id, name, unit, current_quantity, price, inventory_type, location, active,
  created_at, updated_at
) VALUES
  -- Photographed: active bar sellables.
  ('c0000001-0000-0000-0000-000000000001', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Vinjak', 'L', 1.40, 3.00, 'sellable', 'bar', true,
   now() - interval '10 minutes', now() - interval '10 minutes'),
  ('c0000002-0000-0000-0000-000000000002', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Rakija', 'L', 0.80, 3.00, 'sellable', 'bar', true,
   now() - interval '10 minutes', now() - interval '10 minutes'),
  -- Not photographed: storage twin, consumable, and a deactivated row.
  ('c0000003-0000-0000-0000-000000000003', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Vinjak', 'L', 20.00, 3.00, 'sellable', 'storage', true,
   now() - interval '10 minutes', now() - interval '10 minutes'),
  ('c0000004-0000-0000-0000-000000000004', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Ubrusi', 'pcs', 50.00, NULL, 'consumable', 'bar', true,
   now() - interval '10 minutes', now() - interval '10 minutes'),
  ('c0000005-0000-0000-0000-000000000005', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Stari artikl', 'L', 9.00, 3.00, 'sellable', 'bar', false,
   now() - interval '10 minutes', now() - interval '10 minutes');

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

-- ---------------------------------------------------------------------------
-- 1-3. Opening a shift photographs the bar, in the same transaction
-- ---------------------------------------------------------------------------
SELECT is(
  public.start_shift_with_snapshot(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid, 100::numeric,
    '11111111-1111-1111-1111-111111111111'::uuid, 'Manager A'
  )->>'status',
  'in_progress',
  'start_shift_with_snapshot opens the shift and returns the row'
);

SELECT is(
  (SELECT count(*) FROM shift_inventory_snapshots snap
   JOIN shifts sh ON sh.id = snap.shift_id
   WHERE snap.snapshot_type = 'start' AND sh.venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  2::bigint,
  'exactly the active bar sellables are photographed — not storage twins, consumables or deactivated rows'
);

SELECT is(
  (SELECT quantity FROM shift_inventory_snapshots
   WHERE snapshot_type = 'start'
     AND inventory_item_id = 'c0000001-0000-0000-0000-000000000001'),
  1.40::numeric(10,2),
  'the opening quantity recorded is the quantity on the bar at open'
);

-- ---------------------------------------------------------------------------
-- 4-5. Authorisation and the one-open-shift rule are enforced server-side
-- ---------------------------------------------------------------------------
SELECT throws_ok(
  $$ SELECT public.start_shift_with_snapshot(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid, 100::numeric,
       '11111111-1111-1111-1111-111111111111'::uuid, 'Manager A') $$,
  'P0001',
  'A shift is already active for this venue',
  'a second open is rejected by the DB, not by a racy client-side pre-check'
);

SET LOCAL request.jwt.claims = '{"sub":"99999999-9999-9999-9999-999999999999","role":"authenticated"}';

SELECT throws_ok(
  $$ SELECT public.start_shift_with_snapshot(
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid, 100::numeric,
       '99999999-9999-9999-9999-999999999999'::uuid, 'Outsider') $$,
  'P0001',
  'Only venue members can start a shift',
  'a non-member cannot open a shift for someone else''s venue'
);

SET LOCAL request.jwt.claims = '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

-- ---------------------------------------------------------------------------
-- 6-8. Repair restores a row lost to the old partial-write bug
--
-- Simulate the exact damage: the shift is live, the item was on the bar at
-- open and has not moved since, but its start row never made it.
-- ---------------------------------------------------------------------------
RESET ROLE;
-- The shift has now been open for five minutes; every fixture item predates it.
UPDATE shifts SET start_time = now() - interval '5 minutes'
WHERE status = 'in_progress';
DELETE FROM shift_inventory_snapshots
WHERE snapshot_type = 'start'
  AND inventory_item_id = 'c0000001-0000-0000-0000-000000000001';
SET LOCAL ROLE authenticated;

SELECT is(
  public.repair_shift_start_snapshots(
    (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  1,
  'repair backfills a start row that is provably recoverable'
);

SELECT is(
  (SELECT quantity FROM shift_inventory_snapshots
   WHERE snapshot_type = 'start'
     AND inventory_item_id = 'c0000001-0000-0000-0000-000000000001'),
  1.40::numeric(10,2),
  'the backfilled opening quantity is the real one, not an estimate'
);

SELECT is(
  public.repair_shift_start_snapshots(
    (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  0,
  'repair is a no-op once the snapshot is complete'
);

-- ---------------------------------------------------------------------------
-- 9-10. Repair REFUSES to invent a baseline it cannot prove
--
-- This is the safety property. An item whose quantity has moved since open,
-- or that did not exist at open, must be left alone — the app then degrades to
-- an honest "correct the current stock instead" path rather than shifting real
-- inventory by a fabricated delta.
-- ---------------------------------------------------------------------------
RESET ROLE;
DELETE FROM shift_inventory_snapshots
WHERE snapshot_type = 'start'
  AND inventory_item_id = 'c0000002-0000-0000-0000-000000000002';
-- Rakija has been poured since the shift opened: its opening count is gone.
-- updated_at is deliberately NOT set here — the update_inventory_items_updated_at
-- BEFORE UPDATE trigger stamps it to now(), which is exactly what happens in
-- production and is what makes this item unrecoverable.
UPDATE inventory_items
SET current_quantity = 0.55
WHERE id = 'c0000002-0000-0000-0000-000000000002';
SET LOCAL ROLE authenticated;

SELECT is(
  public.repair_shift_start_snapshots(
    (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  0,
  'an item that moved since open is NOT given a fabricated opening count'
);

-- Restore Rakija so the next assertion isolates the created_at rule.
RESET ROLE;
INSERT INTO shift_inventory_snapshots(
  shift_id, inventory_item_id, quantity, snapshot_type, price, item_name, unit
)
SELECT id, 'c0000002-0000-0000-0000-000000000002', 0.80, 'start', 3.00, 'Rakija', 'L'
FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
-- An item that arrived at the bar after the shift opened.
INSERT INTO inventory_items(
  id, venue_id, name, unit, current_quantity, price, inventory_type, location, active,
  created_at, updated_at
) VALUES
  ('c0000006-0000-0000-0000-000000000006', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'Konjak', 'L', 0.70, 4.00, 'sellable', 'bar', true,
   now(), now());
SET LOCAL ROLE authenticated;

SELECT is(
  public.repair_shift_start_snapshots(
    (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  0,
  'an item that did not exist at open is NOT given an invented opening count'
);

-- ---------------------------------------------------------------------------
-- 11. Completed shifts are never rewritten after the fact
-- ---------------------------------------------------------------------------
RESET ROLE;
UPDATE shifts SET status = 'completed', end_time = now() + interval '2 minutes'
WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
SET LOCAL ROLE authenticated;

SELECT is(
  public.repair_shift_start_snapshots(
    (SELECT id FROM shifts WHERE status = 'completed' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  0,
  'a completed shift is never backfilled — its numbers have already been reported'
);

-- ---------------------------------------------------------------------------
-- 12-13. Closing photographs the bar in one statement, and is idempotent
-- ---------------------------------------------------------------------------
RESET ROLE;
UPDATE shifts SET status = 'in_progress', end_time = NULL
WHERE venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
SET LOCAL ROLE authenticated;

SELECT is(
  public.take_shift_end_snapshot(
    (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid
  ),
  3,
  'closing photographs every active bar sellable in one statement'
);

SELECT lives_ok(
  $$ SELECT public.take_shift_end_snapshot(
       (SELECT id FROM shifts WHERE status = 'in_progress' AND venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
       'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid) $$,
  'a retried close overwrites its snapshot instead of failing on the unique constraint'
);

SELECT * FROM finish();
ROLLBACK;
