-- ============================================================================
-- Enable RLS on shift_costs (was completely unprotected)
-- ============================================================================
-- shift_costs was created without RLS: every venue's cash withdrawal and
-- consumption entries were readable and writable by any holder of the anon key.
--
-- Write model after this migration:
--   - INSERT/DELETE directly from the app only while the shift is in_progress
--     (any active venue member — matches current app behaviour).
--   - All mutations on completed shifts go through the manager-only
--     SECURITY DEFINER RPCs (add/update/delete_shift_cost_and_refresh), which
--     bypass RLS.
--   - No direct UPDATE for regular users.

ALTER TABLE public.shift_costs ENABLE ROW LEVEL SECURITY;

-- venue_id had no foreign key, so rows were not cascade-deleted with the venue
-- and could reference nonexistent venues. NOT VALID so the migration cannot
-- fail on pre-existing orphans; validate separately after cleaning any up.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'shift_costs_venue_id_fkey'
  ) THEN
    ALTER TABLE public.shift_costs
      ADD CONSTRAINT shift_costs_venue_id_fkey
      FOREIGN KEY (venue_id) REFERENCES public.venues(id) ON DELETE CASCADE
      NOT VALID;
  END IF;
END $$;

DROP POLICY IF EXISTS "System admins can manage shift costs" ON public.shift_costs;
CREATE POLICY "System admins can manage shift costs"
  ON public.shift_costs FOR ALL
  TO authenticated
  USING (is_system_admin())
  WITH CHECK (is_system_admin());

DROP POLICY IF EXISTS "Venue members can view shift costs" ON public.shift_costs;
CREATE POLICY "Venue members can view shift costs"
  ON public.shift_costs FOR SELECT
  TO authenticated
  USING ((SELECT public.is_venue_member(shift_costs.venue_id)));

DROP POLICY IF EXISTS "Venue members can insert shift costs on active shifts" ON public.shift_costs;
CREATE POLICY "Venue members can insert shift costs on active shifts"
  ON public.shift_costs FOR INSERT
  TO authenticated
  WITH CHECK (
    (SELECT public.is_venue_member(shift_costs.venue_id))
    AND EXISTS (
      SELECT 1 FROM public.shifts s
      WHERE s.id = shift_costs.shift_id
        AND s.venue_id = shift_costs.venue_id
        AND s.status = 'in_progress'
    )
  );

DROP POLICY IF EXISTS "Venue members can delete shift costs on active shifts" ON public.shift_costs;
CREATE POLICY "Venue members can delete shift costs on active shifts"
  ON public.shift_costs FOR DELETE
  TO authenticated
  USING (
    (SELECT public.is_venue_member(shift_costs.venue_id))
    AND EXISTS (
      SELECT 1 FROM public.shifts s
      WHERE s.id = shift_costs.shift_id
        AND s.venue_id = shift_costs.venue_id
        AND s.status = 'in_progress'
    )
  );
