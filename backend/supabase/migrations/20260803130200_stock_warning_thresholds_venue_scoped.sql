-- ============================================================================
-- Venue-scope stock_warning_thresholds policies
-- ============================================================================
-- The original policies were USING (true) / WITH CHECK (true) for all
-- authenticated users: any user could read and rewrite any venue's thresholds.
-- Reads stay venue-member; writes are manager-only (thresholds are edited in
-- the manager settings screen only).

DROP POLICY IF EXISTS "Authenticated users can read stock warning thresholds" ON stock_warning_thresholds;
DROP POLICY IF EXISTS "Authenticated users can insert stock warning thresholds" ON stock_warning_thresholds;
DROP POLICY IF EXISTS "Authenticated users can update stock warning thresholds" ON stock_warning_thresholds;

CREATE POLICY "System admins can manage stock warning thresholds"
  ON stock_warning_thresholds FOR ALL
  TO authenticated
  USING (is_system_admin())
  WITH CHECK (is_system_admin());

CREATE POLICY "Venue members can view stock warning thresholds"
  ON stock_warning_thresholds FOR SELECT
  TO authenticated
  USING ((SELECT public.is_venue_member(stock_warning_thresholds.venue_id)));

CREATE POLICY "Venue managers can insert stock warning thresholds"
  ON stock_warning_thresholds FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT public.is_venue_manager(stock_warning_thresholds.venue_id)));

CREATE POLICY "Venue managers can update stock warning thresholds"
  ON stock_warning_thresholds FOR UPDATE
  TO authenticated
  USING ((SELECT public.is_venue_manager(stock_warning_thresholds.venue_id)))
  WITH CHECK ((SELECT public.is_venue_manager(stock_warning_thresholds.venue_id)));

CREATE POLICY "Venue managers can delete stock warning thresholds"
  ON stock_warning_thresholds FOR DELETE
  TO authenticated
  USING ((SELECT public.is_venue_manager(stock_warning_thresholds.venue_id)));
