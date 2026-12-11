-- ============================================================================
-- Make the shift opening/closing snapshot atomic
-- ============================================================================
-- Bug this fixes
-- --------------
-- startShift() inserted the shifts row first, then looped over every bar
-- sellable doing ONE network round-trip per item to write its 'start' snapshot
-- (ShiftService._takeSnapshot). Nothing wrapped the two steps in a transaction.
--
-- If any single round-trip failed — flaky mobile data, a timeout, a brief 5xx,
-- a token refresh landing badly — the loop threw, the Dart caller surfaced
-- "Failed to start shift", and yet the shifts row was already committed and
-- in_progress. Nothing rolled it back and nothing retried the remaining items.
-- getActiveShift() then found that shift on the next app load and showed it as
-- perfectly normal, so the partial write became invisible.
--
-- The user-visible symptom was the manager correction "Početno stanje je bilo
-- pogrešno" failing with "Nema početnog snapshota za ovaj artikl" for an item
-- that demonstrably WAS on the bar when the shift opened. Rare (needs a blip
-- during the few seconds of shift start), non-reproducible, different items
-- each time (the item query has no ORDER BY), and self-healing at the next
-- shift start. Exactly the reported symptom set.
--
-- Fix
-- ---
-- Do it server-side in one statement, inside one transaction:
--   * start_shift_with_snapshot  — shift row + all 'start' rows, all-or-nothing
--   * take_shift_end_snapshot    — same for 'end', one round-trip
--   * repair_shift_start_snapshots — heals shifts already damaged by the old path
--
-- Either the caller gets a shift with a complete opening snapshot, or it gets
-- no shift at all and a clean error it can retry. The partial state that caused
-- this bug is no longer representable.

-- ----------------------------------------------------------------------------
-- Which items belong in a bar snapshot. Kept in one place so the start, end and
-- repair paths can never drift apart the way Dart and SQL just did.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.shift_snapshot_items(p_venue_id uuid)
RETURNS TABLE (
  id uuid,
  name text,
  unit text,
  price numeric,
  current_quantity numeric,
  created_at timestamptz,
  updated_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT i.id, i.name, i.unit, i.price, i.current_quantity,
         i.created_at, i.updated_at
  FROM public.inventory_items i
  WHERE i.venue_id = p_venue_id
    AND i.active
    AND i.location = 'bar'
    AND i.inventory_type = 'sellable';
$$;

COMMENT ON FUNCTION public.shift_snapshot_items(uuid) IS
  'Bar sellables that get a shift snapshot. Single source of truth for start/end/repair. INTERNAL: takes a venue_id with no membership check, so it must never be granted to authenticated — the three callers below check membership first.';

-- ----------------------------------------------------------------------------
-- Open a shift and photograph the bar, atomically.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.start_shift_with_snapshot(
  p_venue_id uuid,
  p_starting_money numeric,
  p_opened_by_user_id uuid,
  p_opened_by_name text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift public.shifts;
BEGIN
  IF NOT public.is_venue_member(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue members can start a shift';
  END IF;

  IF p_starting_money IS NULL OR p_starting_money < 0 THEN
    RAISE EXCEPTION 'Starting money must be non-negative';
  END IF;

  -- start_time is left to its DB default now(); see
  -- 20260402120000_shifts_start_time_default_now.sql for why clients must not
  -- send it. The partial unique index shifts_one_in_progress_per_venue turns a
  -- concurrent double-open into a unique_violation, caught below.
  BEGIN
    INSERT INTO public.shifts (
      venue_id, status, starting_money, opened_by_user_id, opened_by_name
    )
    VALUES (
      p_venue_id, 'in_progress', p_starting_money, p_opened_by_user_id, p_opened_by_name
    )
    RETURNING * INTO v_shift;
  EXCEPTION
    WHEN unique_violation THEN
      RAISE EXCEPTION 'A shift is already active for this venue';
  END;

  -- Same transaction: either every bar sellable is photographed, or the shift
  -- row above is rolled back with it.
  INSERT INTO public.shift_inventory_snapshots (
    shift_id, inventory_item_id, quantity, snapshot_type, price, item_name, unit
  )
  SELECT v_shift.id, s.id, s.current_quantity, 'start', s.price, s.name, s.unit
  FROM public.shift_snapshot_items(p_venue_id) s
  ON CONFLICT (shift_id, inventory_item_id, snapshot_type) DO NOTHING;

  RETURN to_jsonb(v_shift);
END;
$$;

COMMENT ON FUNCTION public.start_shift_with_snapshot(uuid, numeric, uuid, text) IS
  'Opens a shift and writes every bar-sellable start snapshot in one transaction. Replaces the per-item loop that could commit a shift with a partial snapshot.';

-- ----------------------------------------------------------------------------
-- Photograph the bar at close, in one round-trip. Idempotent: re-running after
-- a failed close overwrites rather than erroring, matching the old upsert.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.take_shift_end_snapshot(
  p_shift_id uuid,
  p_venue_id uuid
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_status text;
  v_count integer;
BEGIN
  IF NOT public.is_venue_member(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue members can snapshot a shift';
  END IF;

  SELECT s.status INTO v_status
  FROM public.shifts s
  WHERE s.id = p_shift_id AND s.venue_id = p_venue_id;

  IF v_status IS NULL THEN
    RAISE EXCEPTION 'Shift not found or venue mismatch';
  END IF;

  IF v_status <> 'in_progress' THEN
    RAISE EXCEPTION 'Only an in-progress shift can be snapshotted';
  END IF;

  INSERT INTO public.shift_inventory_snapshots (
    shift_id, inventory_item_id, quantity, snapshot_type, price, item_name, unit
  )
  SELECT p_shift_id, s.id, s.current_quantity, 'end', s.price, s.name, s.unit
  FROM public.shift_snapshot_items(p_venue_id) s
  ON CONFLICT (shift_id, inventory_item_id, snapshot_type) DO UPDATE
  SET quantity  = EXCLUDED.quantity,
      price     = EXCLUDED.price,
      item_name = EXCLUDED.item_name,
      unit      = EXCLUDED.unit;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

COMMENT ON FUNCTION public.take_shift_end_snapshot(uuid, uuid) IS
  'Writes every bar-sellable end snapshot for a shift in one statement. Idempotent.';

-- ----------------------------------------------------------------------------
-- Heal shifts already damaged by the old per-item loop.
--
-- IMPORTANT — why this only ever repairs SOME items:
-- An opening count that was never recorded cannot be recovered by guessing.
-- inventory_logs keys history by item_name, not inventory_item_id, so a rename
-- silently breaks per-item reconstruction. And a wrong number here is not
-- harmless: the correction dialog applies (entered - recorded_start) as a DELTA
-- to live stock, so a fabricated baseline would quietly corrupt real inventory.
--
-- So we repair only when the opening quantity is PROVABLE, never estimated:
--   created_at <= start_time  -> the item existed when the shift opened
--   updated_at <= start_time  -> its quantity has not moved since
--
-- Every write path that changes current_quantity also stamps updated_at
-- (manager_service.updateQuantity, adjust_inventory_quantity_atomic,
-- sell_serving_atomic), so an untouched updated_at is proof that
-- current_quantity still holds the value it had at open. Renames/price edits
-- also stamp updated_at, which only makes this skip an item it could have
-- fixed — conservative in the safe direction.
--
-- Items that HAVE moved are deliberately left alone; the app degrades to an
-- honest "correct the current stock instead" path rather than inventing a past.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.repair_shift_start_snapshots(
  p_shift_id uuid,
  p_venue_id uuid
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_start timestamptz;
  v_status text;
  v_count integer;
BEGIN
  IF NOT public.is_venue_member(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue members can repair a shift snapshot';
  END IF;

  SELECT s.start_time, s.status INTO v_start, v_status
  FROM public.shifts s
  WHERE s.id = p_shift_id AND s.venue_id = p_venue_id;

  IF v_start IS NULL THEN
    RAISE EXCEPTION 'Shift not found or venue mismatch';
  END IF;

  -- Only live shifts. A completed shift's numbers are already reported on;
  -- backfilling them after the fact would rewrite history.
  IF v_status <> 'in_progress' THEN
    RETURN 0;
  END IF;

  INSERT INTO public.shift_inventory_snapshots (
    shift_id, inventory_item_id, quantity, snapshot_type, price, item_name, unit, notes
  )
  SELECT p_shift_id, s.id, s.current_quantity, 'start', s.price, s.name, s.unit,
         'Automatski dopunjeno: snimak otvaranja smjene nije bio potpun.'
  FROM public.shift_snapshot_items(p_venue_id) s
  WHERE s.created_at <= v_start
    AND s.updated_at <= v_start
    AND NOT EXISTS (
      SELECT 1
      FROM public.shift_inventory_snapshots existing
      WHERE existing.shift_id = p_shift_id
        AND existing.inventory_item_id = s.id
        AND existing.snapshot_type = 'start'
    )
  ON CONFLICT (shift_id, inventory_item_id, snapshot_type) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

COMMENT ON FUNCTION public.repair_shift_start_snapshots(uuid, uuid) IS
  'Backfills missing start snapshots on an in-progress shift, but only where the opening quantity is provable (item untouched since start_time). Never estimates.';

-- ----------------------------------------------------------------------------
-- Grants
-- ----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.shift_snapshot_items(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.start_shift_with_snapshot(uuid, numeric, uuid, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.take_shift_end_snapshot(uuid, uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.repair_shift_start_snapshots(uuid, uuid) FROM PUBLIC;

GRANT EXECUTE ON FUNCTION public.start_shift_with_snapshot(uuid, numeric, uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.take_shift_end_snapshot(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.repair_shift_start_snapshots(uuid, uuid) TO authenticated;
