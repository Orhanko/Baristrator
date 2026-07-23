-- ============================================================================
-- Add Employee Fields to Memberships Table
-- ============================================================================
-- This migration adds employee_name and employee_email columns to the
-- memberships table to store employee information for quick access without
-- needing to join with auth.users table

-- Add employee_name column
ALTER TABLE memberships
ADD COLUMN IF NOT EXISTS employee_name TEXT;

-- Add employee_email column
ALTER TABLE memberships
ADD COLUMN IF NOT EXISTS employee_email TEXT;

-- Add indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_memberships_employee_email 
ON memberships(employee_email);

-- Add comments to document the purpose
COMMENT ON COLUMN memberships.employee_name IS 'Stores the employee full name for quick access without joining auth.users';
COMMENT ON COLUMN memberships.employee_email IS 'Stores the employee email for quick access without joining auth.users';
