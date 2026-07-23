-- Manager-only: add a cost entry to a completed shift and refresh shifts.cost.

CREATE OR REPLACE FUNCTION public.add_shift_cost_and_refresh(
  p_shift_id uuid,
  p_venue_id uuid,
  p_type text,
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
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can add forgotten shift costs';
  END IF;

  IF p_type NOT IN ('withdrawal', 'consumption') THEN
    RAISE EXCEPTION 'Invalid cost type';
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
    RAISE EXCEPTION 'Shift must be completed to add forgotten costs';
  END IF;

  INSERT INTO public.shift_costs (
    shift_id,
    venue_id,
    type,
    amount,
    description
  ) VALUES (
    p_shift_id,
    p_venue_id,
    p_type,
    p_amount,
    p_description
  );

  SELECT coalesce(sum(amount), 0) INTO v_cost
  FROM public.shift_costs
  WHERE shift_id = p_shift_id;

  UPDATE public.shifts
  SET cost = v_cost
  WHERE id = p_shift_id;

  RETURN v_cost;
END;
$$;

COMMENT ON FUNCTION public.add_shift_cost_and_refresh IS
  'Manager-only: append one shift cost row and return new total; updates shifts.cost on completed shifts.';

REVOKE ALL ON FUNCTION public.add_shift_cost_and_refresh(uuid, uuid, text, numeric, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.add_shift_cost_and_refresh(uuid, uuid, text, numeric, text) TO authenticated;
