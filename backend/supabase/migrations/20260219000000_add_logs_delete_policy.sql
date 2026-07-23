-- ============================================================================
-- Add DELETE policy for inventory_logs
-- ============================================================================
-- Allow managers to delete logs for their venue

-- Managers can delete logs for their venue
CREATE POLICY "Managers can delete logs for their venue"
  ON inventory_logs
  FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM memberships
      WHERE memberships.venue_id = inventory_logs.venue_id
      AND memberships.user_id = auth.uid()
      AND memberships.role = 'manager'
      AND memberships.active = true
    )
  );

-- System admins can delete any logs
CREATE POLICY "System admins can delete logs"
  ON inventory_logs
  FOR DELETE
  USING (is_system_admin());
