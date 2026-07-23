-- ============================================================================
-- Shift sale adjustments: manager corrections to logged menu/sales totals.
-- Expected money = sum(shift_sales.quantity * price) + sum(adjustments.delta * price).
-- For completed shifts, updates shifts.expected_money so surplus/shortage stays correct.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.shift_sale_adjustments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES public.shifts(id) ON DELETE CASCADE,
  venue_id uuid NOT NULL REFERENCES public.venues(id) ON DELETE CASCADE,
  inventory_item_id uuid NOT NULL REFERENCES public.inventory_items(id) ON DELETE CASCADE,
  item_name text NOT NULL,
  delta_quantity numeric(10, 2) NOT NULL,
  price numeric(10, 2) NOT NULL,
  unit text NOT NULL,
  reason text,
  created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_shift_sale_adjustments_shift_id
  ON public.shift_sale_adjustments(shift_id);

CREATE INDEX IF NOT EXISTS idx_shift_sale_adjustments_venue_id
  ON public.shift_sale_adjustments(venue_id);

COMMENT ON TABLE public.shift_sale_adjustments IS
  'Manager corrections to shift sales; delta_quantity may be negative. Revenue effect = delta_quantity * price.';

ALTER TABLE public.shift_sale_adjustments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "System admins can view all shift sale adjustments"
  ON public.shift_sale_adjustments;
CREATE POLICY "System admins can view all shift sale adjustments"
  ON public.shift_sale_adjustments FOR SELECT
  USING (is_system_admin());

DROP POLICY IF EXISTS "Venue members can view shift sale adjustments"
  ON public.shift_sale_adjustments;
CREATE POLICY "Venue members can view shift sale adjustments"
  ON public.shift_sale_adjustments FOR SELECT
  USING (public.is_venue_member(venue_id));

-- Inserts only via SECURITY DEFINER RPC (managers); no direct INSERT for authenticated.

-- ---------------------------------------------------------------------------
-- apply_shift_sale_adjustment: insert one adjustment row + refresh expected_money
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.apply_shift_sale_adjustment(
  p_shift_id uuid,
  p_venue_id uuid,
  p_inventory_item_id uuid,
  p_item_name text,
  p_delta_quantity numeric,
  p_price numeric,
  p_unit text,
  p_reason text DEFAULT NULL
)
RETURNS numeric
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_shift_venue uuid;
  v_status text;
  v_expected numeric;
BEGIN
  IF NOT public.is_venue_manager(p_venue_id) THEN
    RAISE EXCEPTION 'Only venue managers can apply sale adjustments';
  END IF;

  IF p_delta_quantity = 0 THEN
    RAISE EXCEPTION 'Delta quantity must be non-zero';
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

  INSERT INTO public.shift_sale_adjustments (
    shift_id,
    venue_id,
    inventory_item_id,
    item_name,
    delta_quantity,
    price,
    unit,
    reason,
    created_by
  ) VALUES (
    p_shift_id,
    p_venue_id,
    p_inventory_item_id,
    p_item_name,
    p_delta_quantity,
    p_price,
    p_unit,
    p_reason,
    auth.uid()
  );

  SELECT coalesce(sum(quantity * price), 0) INTO v_expected
  FROM public.shift_sales
  WHERE shift_id = p_shift_id;

  v_expected := v_expected + coalesce(
    (
      SELECT sum(delta_quantity * price)
      FROM public.shift_sale_adjustments
      WHERE shift_id = p_shift_id
    ),
    0
  );

  IF v_status = 'completed' THEN
    UPDATE public.shifts
    SET expected_money = v_expected
    WHERE id = p_shift_id;
  END IF;

  RETURN v_expected;
END;
$$;

COMMENT ON FUNCTION public.apply_shift_sale_adjustment IS
  'Manager-only: append one sale adjustment and return new expected revenue; updates shifts.expected_money when shift is completed.';

REVOKE ALL ON FUNCTION public.apply_shift_sale_adjustment(uuid, uuid, uuid, text, numeric, numeric, text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.apply_shift_sale_adjustment(uuid, uuid, uuid, text, numeric, numeric, text, text) TO authenticated;
