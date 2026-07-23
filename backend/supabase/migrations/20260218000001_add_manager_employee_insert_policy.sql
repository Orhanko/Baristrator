-- ============================================================================
-- Add RLS Policy for Managers to Insert Employee Memberships
-- ============================================================================
-- This allows managers to create employee accounts for their venue

-- Drop existing policy if it exists (for idempotency)
DROP POLICY IF EXISTS "Managers can insert employee memberships for their venue" ON memberships;

-- Create policy allowing managers to insert employee memberships
CREATE POLICY "Managers can insert employee memberships for their venue"
  ON memberships
  FOR INSERT
  WITH CHECK (
    -- The new membership must be for role 'employee'
    role = 'employee'
    AND
    -- The user creating it must be a manager of the same venue
    EXISTS (
      SELECT 1
      FROM memberships AS manager_membership
      WHERE manager_membership.user_id = auth.uid()
        AND manager_membership.venue_id = memberships.venue_id
        AND manager_membership.role = 'manager'
        AND manager_membership.active = true
    )
  );

-- Add comment
COMMENT ON POLICY "Managers can insert employee memberships for their venue" ON memberships 
IS 'Allows managers to create employee accounts for their venue through the Employee Management feature';
