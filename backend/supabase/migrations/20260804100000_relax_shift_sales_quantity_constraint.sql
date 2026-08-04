-- ============================================================================
-- URGENT: relax shift_sales quantity constraint (regression fix)
-- ============================================================================
-- 20260803130400 added CHECK (quantity > 0) on the assumption that sales are
-- always positive and corrections go through shift_sale_adjustments.
-- Production data disproves that: a shift_sales row with quantity = -1.00
-- exists (recorded 2026-08-01 during live café use). Because the constraint
-- was added NOT VALID, that row survived — but any NEW negative-quantity sale
-- would now be rejected, which could break a real workflow in a live venue.
--
-- Relaxing to `quantity <> 0`: still rejects meaningless zero-quantity rows,
-- but permits the negative (refund / correction) case that production uses.

ALTER TABLE public.shift_sales DROP CONSTRAINT IF EXISTS shift_sales_quantity_positive;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'shift_sales_quantity_nonzero') THEN
    ALTER TABLE public.shift_sales
      ADD CONSTRAINT shift_sales_quantity_nonzero CHECK (quantity <> 0) NOT VALID;
  END IF;
END $$;

COMMENT ON CONSTRAINT shift_sales_quantity_nonzero ON public.shift_sales IS
  'Sales quantity must be non-zero. Negative values are permitted and act as refunds/corrections (expected_money sums quantity * price).';
