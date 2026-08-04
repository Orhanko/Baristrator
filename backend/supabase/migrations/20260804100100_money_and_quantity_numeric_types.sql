-- ============================================================================
-- Fix #4: exact decimal types for money / threshold quantities
-- ============================================================================
-- shift_costs.amount and stock_warning_thresholds.low_stock_* were
-- `double precision` (binary floating point) while every other money column is
-- `numeric`. Floating point cannot represent most decimal fractions exactly,
-- so summing cost entries drifts — and shifts.cost is the number a café owner
-- reconciles against physical cash in the till.
--
-- Note the cost RPCs already declare p_amount as numeric, so each insert was
-- being converted numeric -> double on write. This removes that conversion.
--
-- Safety: verified against a full production data replica before writing this
-- migration — 0 of 116 shift_costs rows and 0 of 2 threshold rows carry more
-- than 2 decimal places, so no existing value changes. The Flutter models
-- parse these with `(json[...] as num).toDouble()`, which handles the JSON
-- numbers PostgREST emits for numeric columns (already proven by the existing
-- numeric columns on shifts, e.g. starting_money).

ALTER TABLE public.shift_costs
  ALTER COLUMN amount TYPE numeric(10, 2) USING round(amount::numeric, 2);

ALTER TABLE public.stock_warning_thresholds
  ALTER COLUMN low_stock_min TYPE numeric(10, 2) USING round(low_stock_min::numeric, 2),
  ALTER COLUMN low_stock_max TYPE numeric(10, 2) USING round(low_stock_max::numeric, 2);

COMMENT ON COLUMN public.shift_costs.amount IS
  'Cost entry amount in KM. numeric(10,2) — exact decimal, never float.';

-- stock_warning_thresholds.updated_at was declared but never maintained
-- (no trigger was ever attached, unlike every other table with updated_at).
DROP TRIGGER IF EXISTS update_stock_warning_thresholds_updated_at ON public.stock_warning_thresholds;
CREATE TRIGGER update_stock_warning_thresholds_updated_at
  BEFORE UPDATE ON public.stock_warning_thresholds
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();
