-- Manager-only correction of shift start inventory snapshot (wrong count at open).

CREATE OR REPLACE FUNCTION public.update_shift_start_snapshot(
  p_shift_id uuid,
  p_venue_id uuid,
  p_inventory_item_id uuid,
  p_new_quantity numeric,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_status text;
  v_updated int;
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can update start snapshots';
  END IF;

  IF p_new_quantity < 0 THEN
    RAISE EXCEPTION 'Quantity must be non-negative';
  END IF;

  SELECT s.status
  INTO v_status
  FROM public.shifts s
  WHERE s.id = p_shift_id
    AND s.venue_id = p_venue_id;

  IF v_status IS NULL THEN
    RAISE EXCEPTION 'Shift not found or venue mismatch';
  END IF;

  IF v_status <> 'in_progress' THEN
    RAISE EXCEPTION 'Start snapshot can only be corrected while the shift is active';
  END IF;

  UPDATE public.shift_inventory_snapshots s
  SET
    quantity = p_new_quantity,
    notes = CASE
      WHEN p_reason IS NOT NULL AND btrim(p_reason) <> '' THEN btrim(p_reason)
      ELSE s.notes
    END
  WHERE s.shift_id = p_shift_id
    AND s.inventory_item_id = p_inventory_item_id
    AND s.snapshot_type = 'start';

  GET DIAGNOSTICS v_updated = ROW_COUNT;
  IF v_updated = 0 THEN
    RAISE EXCEPTION 'No start snapshot for this item (only bar sellables are snapshotted at shift start)';
  END IF;
END;
$$;

COMMENT ON FUNCTION public.update_shift_start_snapshot(uuid, uuid, uuid, numeric, text) IS
  'Manager-only: set shift_inventory_snapshots.quantity for snapshot_type=start on an in-progress shift.';

REVOKE ALL ON FUNCTION public.update_shift_start_snapshot(uuid, uuid, uuid, numeric, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_shift_start_snapshot(uuid, uuid, uuid, numeric, text) TO authenticated;
