-- ============================================================================
-- inventory_logs: created_by + RLS — managers keep full venue visibility;
-- employees only SELECT rows they created (created_by = auth.uid()).
-- No backfill for historical rows (they remain visible to managers only).
-- ============================================================================

ALTER TABLE public.inventory_logs
  ADD COLUMN IF NOT EXISTS created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL;

COMMENT ON COLUMN public.inventory_logs.created_by IS
  'Auth user who performed the action; set by trigger on INSERT. Employee log visibility is scoped by this column.';

CREATE INDEX IF NOT EXISTS idx_inventory_logs_created_by
  ON public.inventory_logs(created_by)
  WHERE created_by IS NOT NULL;

CREATE OR REPLACE FUNCTION public.set_inventory_log_created_by()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.created_by := auth.uid();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS inventory_logs_set_created_by ON public.inventory_logs;

CREATE TRIGGER inventory_logs_set_created_by
  BEFORE INSERT ON public.inventory_logs
  FOR EACH ROW
  EXECUTE FUNCTION public.set_inventory_log_created_by();

-- Previous policy allowed any venue member to read all logs; split by role.
DROP POLICY IF EXISTS "Managers can view their venue logs" ON public.inventory_logs;

-- Idempotent: remote may already have these policies if migration was partially applied.
DROP POLICY IF EXISTS "Venue managers can view all venue logs" ON public.inventory_logs;
DROP POLICY IF EXISTS "Employees can view own inventory logs" ON public.inventory_logs;

-- Managers: unchanged behavior — all logs for their venue (including NULL created_by).
CREATE POLICY "Venue managers can view all venue logs"
  ON public.inventory_logs
  FOR SELECT
  USING (public.is_venue_manager(inventory_logs.venue_id));

-- Employees: only their own actions.
CREATE POLICY "Employees can view own inventory logs"
  ON public.inventory_logs
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1
      FROM public.memberships m
      WHERE m.venue_id = inventory_logs.venue_id
        AND m.user_id = auth.uid()
        AND m.active = true
        AND m.role = 'employee'
    )
    AND inventory_logs.created_by = auth.uid()
  );
