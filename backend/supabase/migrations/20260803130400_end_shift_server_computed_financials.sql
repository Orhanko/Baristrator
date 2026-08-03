-- ============================================================================
-- Server-computed shift financials
-- ============================================================================
-- end_shift_at_server_time previously stored client-supplied p_cost and
-- p_expected_money verbatim: a modified client could close a shift with
-- arbitrary revenue/cost figures. The function now derives both server-side:
--   expected_money = sum(shift_sales.quantity * price)
--                  + sum(shift_sale_adjustments.delta_quantity * price)
--     (same formula as apply_shift_sale_adjustment)
--   cost           = sum(shift_costs.amount)
-- p_cost / p_expected_money are kept in the signature so already-deployed
-- clients keep working, but their values are ignored.
-- p_total_money stays client-supplied: it is the physically counted drawer
-- cash and cannot be derived.
--
-- SECURITY INVOKER on purpose: the shifts UPDATE policy
-- (20260303220000) decides who may close the shift.

CREATE OR REPLACE FUNCTION public.end_shift_at_server_time(
  p_shift_id uuid,
  p_total_money numeric,
  p_cost numeric DEFAULT NULL,
  p_expected_money numeric DEFAULT NULL
)
RETURNS shifts
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_expected numeric;
  v_cost numeric;
  v_shift public.shifts%ROWTYPE;
BEGIN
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

  SELECT coalesce(sum(amount), 0) INTO v_cost
  FROM public.shift_costs
  WHERE shift_id = p_shift_id;

  UPDATE public.shifts
  SET
    end_time = now(),
    status = 'completed',
    total_money = p_total_money,
    cost = v_cost,
    expected_money = v_expected
  WHERE id = p_shift_id
    AND status = 'in_progress'
  RETURNING * INTO v_shift;

  RETURN v_shift;
END;
$$;

COMMENT ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) IS
  'Closes an in_progress shift with end_time = now(). cost and expected_money are computed server-side from shift_costs / shift_sales + adjustments; the p_cost / p_expected_money arguments are ignored (kept for older clients).';

REVOKE ALL ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) TO service_role;

-- ----------------------------------------------------------------------------
-- Harden shift_sales rows themselves (expected_money is only as trustworthy
-- as the rows it sums).
-- ----------------------------------------------------------------------------

-- Sales are always positive quantities at non-negative prices; corrections go
-- through shift_sale_adjustments. NOT VALID so pre-existing rows can't break
-- the migration.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'shift_sales_quantity_positive') THEN
    ALTER TABLE public.shift_sales
      ADD CONSTRAINT shift_sales_quantity_positive CHECK (quantity > 0) NOT VALID;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'shift_sales_price_nonnegative') THEN
    ALTER TABLE public.shift_sales
      ADD CONSTRAINT shift_sales_price_nonnegative CHECK (price >= 0) NOT VALID;
  END IF;
END $$;

-- The client sends the sale price from in-memory state; nothing verified it.
-- Enforce that the price matches the item's current price or one of the item's
-- serving-option prices, that the item belongs to the sale's venue, and that
-- the shift belongs to the sale's venue and is in progress.
CREATE OR REPLACE FUNCTION public.validate_shift_sale()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_price_ok boolean;
BEGIN
  -- Service-role / maintenance contexts (no JWT) are not restricted.
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.shifts s
    WHERE s.id = NEW.shift_id
      AND s.venue_id = NEW.venue_id
      AND s.status = 'in_progress'
  ) THEN
    RAISE EXCEPTION 'Sale must belong to an in-progress shift of the same venue';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.inventory_items i
    WHERE i.id = NEW.inventory_item_id
      AND i.venue_id = NEW.venue_id
      AND i.price IS NOT NULL
      AND i.price = NEW.price
  ) OR EXISTS (
    SELECT 1
    FROM public.inventory_serving_options o
    JOIN public.inventory_items i ON i.id = o.inventory_item_id
    WHERE o.inventory_item_id = NEW.inventory_item_id
      AND i.venue_id = NEW.venue_id
      AND o.price = NEW.price
  ) INTO v_price_ok;

  IF NOT v_price_ok THEN
    RAISE EXCEPTION 'Sale price does not match the item''s price or any serving option price';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS validate_shift_sale ON public.shift_sales;
CREATE TRIGGER validate_shift_sale
  BEFORE INSERT ON public.shift_sales
  FOR EACH ROW
  EXECUTE FUNCTION public.validate_shift_sale();
