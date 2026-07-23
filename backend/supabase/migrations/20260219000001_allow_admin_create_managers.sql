-- ============================================================================
-- Allow System Admins to Create Manager Memberships
-- ============================================================================
-- This adds a specific policy for system admins to create manager memberships

-- Create a policy for system admins to insert manager memberships
CREATE POLICY "System admins can insert manager memberships"
  ON memberships
  FOR INSERT
  WITH CHECK (
    role = 'manager'
    AND is_system_admin()
  );

-- Add comment
COMMENT ON POLICY "System admins can insert manager memberships" ON memberships 
IS 'Allows system administrators to create manager memberships for any venue.';
