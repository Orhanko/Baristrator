-- ============================================================================
-- Manager-only: update completed shift total_money (stvarna gotovina) + audit log
-- ============================================================================

CREATE OR REPLACE FUNCTION public.update_shift_total_money(
  p_shift_id uuid,
  p_venue_id uuid,
  p_new_total_money numeric,
  p_employee_name text DEFAULT NULL
)
RETURNS public.shifts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift public.shifts%ROWTYPE;
  v_old_total_money numeric(10, 2);
  v_employee_name text;
  v_old_text text;
  v_new_text text;
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can update shift total money';
  END IF;

  IF p_new_total_money IS NULL OR p_new_total_money < 0 THEN
    RAISE EXCEPTION 'Total money must be non-negative';
  END IF;

  SELECT *
  INTO v_shift
  FROM public.shifts s
  WHERE s.id = p_shift_id
    AND s.venue_id = p_venue_id;

  IF v_shift.id IS NULL THEN
    RAISE EXCEPTION 'Shift not found or venue mismatch';
  END IF;

  IF v_shift.status <> 'completed' THEN
    RAISE EXCEPTION 'Total money can only be changed on completed shifts';
  END IF;

  v_old_total_money := coalesce(v_shift.total_money, 0);

  SELECT coalesce(m.employee_name, 'Nepoznato')
  INTO v_employee_name
  FROM public.memberships m
  WHERE m.venue_id = p_venue_id
    AND m.user_id = auth.uid()
    AND m.active = true
  LIMIT 1;

  v_employee_name :=
    coalesce(nullif(btrim(p_employee_name), ''), v_employee_name, 'Nepoznato');

  v_old_text := to_char(v_old_total_money, 'FM999999990.00');
  v_new_text := to_char(p_new_total_money, 'FM999999990.00');

  UPDATE public.shifts
  SET total_money = p_new_total_money
  WHERE id = p_shift_id
    AND venue_id = p_venue_id
  RETURNING * INTO v_shift;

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
    'Stvarna gotovina (smjena) ' || v_old_text || ' → ' || v_new_text,
    p_new_total_money,
    'KM',
    'shift_cash',
    v_employee_name,
    'Promjena: ' || v_old_text || ' KM → ' || v_new_text || ' KM'
  );

  RETURN v_shift;
END;
$$;

COMMENT ON FUNCTION public.update_shift_total_money(uuid, uuid, numeric, text) IS
  'Manager-only: updates shifts.total_money for a completed shift and writes an inventory_logs shift_cash audit row.';

REVOKE ALL ON FUNCTION public.update_shift_total_money(uuid, uuid, numeric, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_shift_total_money(uuid, uuid, numeric, text) TO authenticated;

