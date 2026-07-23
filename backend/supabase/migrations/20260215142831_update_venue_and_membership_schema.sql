-- ============================================================================
-- Update Venue and Membership Schema
-- Remove email, phone, timezone from venues
-- Add phone and email to memberships for manager contact information
-- ============================================================================

-- Remove email, phone columns from venues table
-- These fields are not needed at venue level
ALTER TABLE venues DROP COLUMN IF EXISTS email;
ALTER TABLE venues DROP COLUMN IF EXISTS phone;

-- Keep timezone but make it optional with a sensible default
-- Some venues might need timezone tracking for shift management
ALTER TABLE venues ALTER COLUMN timezone DROP NOT NULL;
ALTER TABLE venues ALTER COLUMN timezone SET DEFAULT NULL;

-- Add phone number to memberships table
-- This allows storing contact info for managers without creating a full employee record
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS phone text;

-- Add full_name to memberships table for better manager display
-- This avoids needing to join with system_admins or auth.users
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS full_name text;

-- Add email to memberships table to avoid querying auth.users
-- This makes it easier to display manager information
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS email text;
