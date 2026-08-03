-- ============================================================================
-- Close authorization bypass in update_shift_starting_money
-- ============================================================================
-- The previous definition (20260429150000) skipped the permission check
-- entirely when shifts.opened_by_user_id was NULL — a state the
-- delete-employee/manager/venue Edge Functions actively create — and never
-- verified venue membership at all. Being SECURITY DEFINER, that let any
-- authenticated user from any venue rewrite such a shift's starting cash and
-- inject inventory_logs rows with an arbitrary employee name.
--
-- Changes vs 20260429150000 (everything else is identical):
--   - requires an active membership in the venue,
--   - the opener/closer/manager check is enforced unconditionally.

CREATE OR REPLACE FUNCTION public.update_shift_starting_money(
  p_shift_id uuid,
  p_venue_id uuid,
  p_new_starting_money numeric,
  p_reason text DEFAULT NULL,
  p_employee_name text DEFAULT NULL
)
RETURNS public.shifts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift public.shifts%ROWTYPE;
  v_old_starting_money numeric(10, 2);
  v_can_edit boolean;
  v_employee_name text;
  v_reason text;
  v_old_text text;
  v_new_text text;
BEGIN
  IF p_new_starting_money < 0 THEN
    RAISE EXCEPTION 'Starting money must be non-negative';
  END IF;

  IF NOT public.is_venue_member(p_venue_id) THEN
    RAISE EXCEPTION 'Not a member of this venue';
  END IF;

  SELECT *
  INTO v_shift
  FROM public.shifts s
  WHERE s.id = p_shift_id
    AND s.venue_id = p_venue_id;

  IF v_shift.id IS NULL THEN
    RAISE EXCEPTION 'Shift not found or venue mismatch';
  END IF;

  IF v_shift.status <> 'in_progress' THEN
    RAISE EXCEPTION 'Starting money can only be changed while the shift is active';
  END IF;

  v_old_starting_money := coalesce(v_shift.starting_money, 0);

  v_can_edit :=
    v_shift.opened_by_user_id = auth.uid()
    OR v_shift.close_shift_allowed_user_id = auth.uid()
    OR public.is_venue_manager(p_venue_id);

  IF NOT v_can_edit THEN
    RAISE EXCEPTION 'Only the user who opened the shift, the user designated to close it, or a manager can change starting money.';
  END IF;

  SELECT coalesce(m.employee_name, 'Nepoznato')
  INTO v_employee_name
  FROM public.memberships m
  WHERE m.venue_id = p_venue_id
    AND m.user_id = auth.uid()
    AND m.active = true
  LIMIT 1;

  v_employee_name := coalesce(nullif(btrim(p_employee_name), ''), v_employee_name, 'Nepoznato');

  v_reason := CASE
    WHEN p_reason IS NOT NULL AND btrim(p_reason) <> '' THEN btrim(p_reason)
    ELSE NULL
  END;

  v_old_text := to_char(v_old_starting_money, 'FM999999990.00');
  v_new_text := to_char(p_new_starting_money, 'FM999999990.00');

  UPDATE public.shifts
  SET starting_money = p_new_starting_money
  WHERE id = p_shift_id
    AND venue_id = p_venue_id
  RETURNING * INTO v_shift;

  INSERT INTO public.shift_starting_money_adjustments (
    shift_id,
    venue_id,
    old_starting_money,
    new_starting_money,
    reason,
    created_by
  ) VALUES (
    p_shift_id,
    p_venue_id,
    v_old_starting_money,
    p_new_starting_money,
    v_reason,
    auth.uid()
  );

  INSERT INTO public.inventory_logs (
    venue_id,
    item_name,
    quantity,
    unit,
    action,
    employee_name,
    notes
  ) VALUES (
    p_venue_id,
    'Izmjena početnog novca ' || v_old_text || ' → ' || v_new_text,
    p_new_starting_money,
    'KM',
    'shift_cash',
    v_employee_name,
    NULL
  );

  RETURN v_shift;
END;
$$;

REVOKE ALL ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text, text) TO service_role;
