-- Manager-only: update or delete a shift cost entry on a completed shift and refresh shifts.cost.

CREATE OR REPLACE FUNCTION public.update_shift_cost_and_refresh(
  p_shift_cost_id uuid,
  p_shift_id uuid,
  p_venue_id uuid,
  p_amount numeric,
  p_description text DEFAULT NULL
)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift_venue uuid;
  v_status text;
  v_cost numeric;
  v_entry_shift uuid;
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can update shift costs';
  END IF;

  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than zero';
  END IF;

  SELECT s.venue_id, s.status
  INTO v_shift_venue, v_status
  FROM public.shifts s
  WHERE s.id = p_shift_id;

  IF v_shift_venue IS NULL THEN
    RAISE EXCEPTION 'Shift not found';
  END IF;

  IF v_shift_venue <> p_venue_id THEN
    RAISE EXCEPTION 'Venue mismatch';
  END IF;

  IF v_status <> 'completed' THEN
    RAISE EXCEPTION 'Shift must be completed to update costs';
  END IF;

  SELECT sc.shift_id
  INTO v_entry_shift
  FROM public.shift_costs sc
  WHERE sc.id = p_shift_cost_id
    AND sc.venue_id = p_venue_id;

  IF v_entry_shift IS NULL THEN
    RAISE EXCEPTION 'Cost entry not found';
  END IF;

  IF v_entry_shift <> p_shift_id THEN
    RAISE EXCEPTION 'Cost entry does not belong to this shift';
  END IF;

  UPDATE public.shift_costs
  SET
    amount = p_amount,
    description = p_description
  WHERE id = p_shift_cost_id;

  SELECT coalesce(sum(amount), 0) INTO v_cost
  FROM public.shift_costs
  WHERE shift_id = p_shift_id;

  UPDATE public.shifts
  SET cost = v_cost
  WHERE id = p_shift_id;

  RETURN v_cost;
END;
$$;

COMMENT ON FUNCTION public.update_shift_cost_and_refresh IS
  'Manager-only: update one shift cost row (amount/description) and return new total; updates shifts.cost on completed shifts.';

REVOKE ALL ON FUNCTION public.update_shift_cost_and_refresh(uuid, uuid, uuid, numeric, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_shift_cost_and_refresh(uuid, uuid, uuid, numeric, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.delete_shift_cost_and_refresh(
  p_shift_cost_id uuid,
  p_shift_id uuid,
  p_venue_id uuid
)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift_venue uuid;
  v_status text;
  v_cost numeric;
  v_entry_shift uuid;
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can delete shift costs';
  END IF;

  SELECT s.venue_id, s.status
  INTO v_shift_venue, v_status
  FROM public.shifts s
  WHERE s.id = p_shift_id;

  IF v_shift_venue IS NULL THEN
    RAISE EXCEPTION 'Shift not found';
  END IF;

  IF v_shift_venue <> p_venue_id THEN
    RAISE EXCEPTION 'Venue mismatch';
  END IF;

  IF v_status <> 'completed' THEN
    RAISE EXCEPTION 'Shift must be completed to delete costs';
  END IF;

  SELECT sc.shift_id
  INTO v_entry_shift
  FROM public.shift_costs sc
  WHERE sc.id = p_shift_cost_id
    AND sc.venue_id = p_venue_id;

  IF v_entry_shift IS NULL THEN
    RAISE EXCEPTION 'Cost entry not found';
  END IF;

  IF v_entry_shift <> p_shift_id THEN
    RAISE EXCEPTION 'Cost entry does not belong to this shift';
  END IF;

  DELETE FROM public.shift_costs
  WHERE id = p_shift_cost_id;

  SELECT coalesce(sum(amount), 0) INTO v_cost
  FROM public.shift_costs
  WHERE shift_id = p_shift_id;

  UPDATE public.shifts
  SET cost = v_cost
  WHERE id = p_shift_id;

  RETURN v_cost;
END;
$$;

COMMENT ON FUNCTION public.delete_shift_cost_and_refresh IS
  'Manager-only: delete one shift cost row and return new total; updates shifts.cost on completed shifts.';

REVOKE ALL ON FUNCTION public.delete_shift_cost_and_refresh(uuid, uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_shift_cost_and_refresh(uuid, uuid, uuid) TO authenticated;
