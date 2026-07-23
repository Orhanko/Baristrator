-- ============================================================================
-- Shift starting money adjustments (audit log)
-- ============================================================================
-- Allows correcting shifts.starting_money during an active shift and stores an
-- immutable audit log row for each change.

CREATE TABLE IF NOT EXISTS public.shift_starting_money_adjustments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES public.shifts(id) ON DELETE CASCADE,
  venue_id uuid NOT NULL REFERENCES public.venues(id) ON DELETE CASCADE,
  old_starting_money numeric(10, 2) NOT NULL,
  new_starting_money numeric(10, 2) NOT NULL,
  reason text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_shift_starting_money_adjustments_shift_id
  ON public.shift_starting_money_adjustments(shift_id);

CREATE INDEX IF NOT EXISTS idx_shift_starting_money_adjustments_venue_id
  ON public.shift_starting_money_adjustments(venue_id);

COMMENT ON TABLE public.shift_starting_money_adjustments IS
  'Audit log for corrections to shifts.starting_money (cash in register at shift start).';

ALTER TABLE public.shift_starting_money_adjustments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "System admins can view all shift starting money adjustments"
  ON public.shift_starting_money_adjustments;
CREATE POLICY "System admins can view all shift starting money adjustments"
  ON public.shift_starting_money_adjustments FOR SELECT
  USING (is_system_admin());

DROP POLICY IF EXISTS "Venue members can view shift starting money adjustments"
  ON public.shift_starting_money_adjustments;
CREATE POLICY "Venue members can view shift starting money adjustments"
  ON public.shift_starting_money_adjustments FOR SELECT
  USING (public.is_venue_member(venue_id));

-- Inserts only via SECURITY DEFINER RPC; no direct INSERT for authenticated.

-- ---------------------------------------------------------------------------
-- update_shift_starting_money: update shifts.starting_money + insert audit row
-- ---------------------------------------------------------------------------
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
    CASE
      WHEN p_reason IS NOT NULL AND btrim(p_reason) <> '' THEN btrim(p_reason)
      ELSE NULL
    END,
    auth.uid()
  );

  RETURN v_shift;
END;
$$;

COMMENT ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text) IS
  'Update shifts.starting_money for an in-progress shift and write an audit log row.';

REVOKE ALL ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.update_shift_starting_money(uuid, uuid, numeric, text) TO authenticated;
