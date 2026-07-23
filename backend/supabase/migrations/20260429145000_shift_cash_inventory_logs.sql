-- ============================================================================
-- Inventory logs: add shift_cash action + log shift starting money changes
-- ============================================================================

-- Extend log_action_enum with a shift cash action
DO $$ BEGIN
  ALTER TYPE public.log_action_enum ADD VALUE 'shift_cash';
EXCEPTION
  WHEN duplicate_object THEN null;
END $$;

COMMENT ON TYPE public.log_action_enum IS
  'Inventory/audit actions: add, remove, move, shift_cash (shift register cash events).';

-- Replace RPC to also write an inventory_logs row so it shows up in LogsTab
CREATE OR REPLACE FUNCTION public.update_shift_starting_money(
  p_shift_id uuid,
  p_venue_id uuid,
  p_new_starting_money numeric,
  p_reason text DEFAULT NULL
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
BEGIN
  IF p_new_starting_money < 0 THEN
    RAISE EXCEPTION 'Starting money must be non-negative';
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

  IF NOT v_can_edit AND v_shift.opened_by_user_id IS NOT NULL THEN
    RAISE EXCEPTION 'Only the user who opened the shift, the user designated to close it, or a manager can change starting money.';
  END IF;

  SELECT coalesce(m.employee_name, 'Nepoznato')
  INTO v_employee_name
  FROM public.memberships m
  WHERE m.venue_id = p_venue_id
    AND m.user_id = auth.uid()
    AND m.active = true
  LIMIT 1;

  v_reason := CASE
    WHEN p_reason IS NOT NULL AND btrim(p_reason) <> '' THEN btrim(p_reason)
    ELSE NULL
  END;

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
    'Početni novac (smjena)',
    p_new_starting_money,
    'KM',
    'shift_cash',
    v_employee_name,
    CASE
      WHEN v_reason IS NOT NULL THEN
        format('Promjena: %.2f KM → %.2f KM. Razlog: %s', v_old_starting_money, p_new_starting_money, v_reason)
      ELSE
        format('Promjena: %.2f KM → %.2f KM', v_old_starting_money, p_new_starting_money)
    END
  );

  RETURN v_shift;
END;
$$;

