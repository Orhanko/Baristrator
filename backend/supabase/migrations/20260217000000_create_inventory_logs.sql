-- ============================================================================
-- Create Inventory Logs Table
-- ============================================================================
-- This table tracks all inventory changes (add, remove, move) for audit purposes

-- Create action enum
DO $$ BEGIN
  CREATE TYPE log_action_enum AS ENUM ('add', 'remove', 'move');
EXCEPTION
  WHEN duplicate_object THEN null;
END $$;

-- Create inventory_logs table
CREATE TABLE IF NOT EXISTS inventory_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  item_name text NOT NULL,
  quantity numeric(10, 2) NOT NULL,
  unit text NOT NULL,
  action log_action_enum NOT NULL,
  from_location location_enum,
  to_location location_enum,
  employee_name text,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Add indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_inventory_logs_venue_id ON inventory_logs(venue_id);
CREATE INDEX IF NOT EXISTS idx_inventory_logs_created_at ON inventory_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_inventory_logs_venue_created ON inventory_logs(venue_id, created_at DESC);

-- Add comments
COMMENT ON TABLE inventory_logs IS 'Audit log of all inventory changes (add, remove, move operations)';
COMMENT ON COLUMN inventory_logs.action IS 'Type of action: add (stock added), remove (stock removed/wasted), move (transferred between locations)';
COMMENT ON COLUMN inventory_logs.from_location IS 'Source location for move/remove operations';
COMMENT ON COLUMN inventory_logs.to_location IS 'Destination location for move/add operations';
COMMENT ON COLUMN inventory_logs.employee_name IS 'Name of the employee who performed the action';
COMMENT ON COLUMN inventory_logs.notes IS 'Additional context (e.g., "Expired batch", "Morning delivery")';

-- Enable Row Level Security
ALTER TABLE inventory_logs ENABLE ROW LEVEL SECURITY;

-- Create policies
-- Managers can view logs for their venue
CREATE POLICY "Managers can view their venue logs"
  ON inventory_logs
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM memberships
      WHERE memberships.venue_id = inventory_logs.venue_id
      AND memberships.user_id = auth.uid()
    )
  );

-- Managers can insert logs for their venue
CREATE POLICY "Managers can insert logs for their venue"
  ON inventory_logs
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM memberships
      WHERE memberships.venue_id = inventory_logs.venue_id
      AND memberships.user_id = auth.uid()
    )
  );

-- System admins can view all logs
CREATE POLICY "System admins can view all logs"
  ON inventory_logs
  FOR SELECT
  USING (is_system_admin());
