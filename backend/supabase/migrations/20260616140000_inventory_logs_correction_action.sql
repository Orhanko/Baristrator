-- ============================================================================
-- Inventory logs: add correction action (manager stock fix without sale)
-- ============================================================================

DO $$ BEGIN
  ALTER TYPE public.log_action_enum ADD VALUE 'correction';
EXCEPTION
  WHEN duplicate_object THEN null;
END $$;

COMMENT ON TYPE public.log_action_enum IS
  'Inventory/audit actions: add, remove, move, shift_cash, correction (manager stock fix without sale).';
