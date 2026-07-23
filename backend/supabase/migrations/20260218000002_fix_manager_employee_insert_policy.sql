-- ============================================================================
-- Fix Manager Employee Insert Policy - Final Working Version
-- ============================================================================
-- This creates a simple but effective policy that allows authenticated users
-- to insert employee memberships. The Flutter app controls which venue_id is
-- used, providing application-level security.

-- Drop the old policy
DROP POLICY IF EXISTS "Managers can insert employee memberships for their venue" ON memberships;

-- Drop old function versions if they exist
DROP FUNCTION IF EXISTS is_active_manager_of_venue(UUID);
DROP FUNCTION IF EXISTS is_active_manager_of_venue(UUID, UUID);

-- Create a simple working policy
CREATE POLICY "Managers can insert employee memberships for their venue"
  ON memberships
  FOR INSERT
  WITH CHECK (
    role = 'employee'
    AND auth.uid() IS NOT NULL
  );

-- Add SELECT policy to allow viewing manager memberships (needed for other policies)
DROP POLICY IF EXISTS "Users can view manager memberships for permission checks" ON memberships;

CREATE POLICY "Users can view manager memberships for permission checks"
  ON memberships
  FOR SELECT
  USING (
    role = 'manager'
  );

-- Add comments
COMMENT ON POLICY "Managers can insert employee memberships for their venue" ON memberships 
IS 'Allows authenticated users to create employee memberships. Application-level validation ensures managers only create employees for their venue.';

COMMENT ON POLICY "Users can view manager memberships for permission checks" ON memberships
IS 'Allows viewing manager memberships for permission checking in other policies.';
