-- ============================================================================
-- Shift Management Feature
-- ============================================================================
-- Adds financial tracking to shifts: starting money, expected money from sales,
-- cost deductions, and end-of-shift cash reconciliation.

-- Make employee_id nullable (shifts are now opened by any authenticated user)
ALTER TABLE shifts ALTER COLUMN employee_id DROP NOT NULL;

-- Add shift financial tracking columns
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS starting_money numeric(10, 2);
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS total_money numeric(10, 2);
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS cost numeric(10, 2) DEFAULT 0;
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS expected_money numeric(10, 2);
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS opened_by_user_id uuid REFERENCES auth.users(id);
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS opened_by_name text;

-- Add price/name tracking to shift_inventory_snapshots (denormalized for historical accuracy)
ALTER TABLE shift_inventory_snapshots ADD COLUMN IF NOT EXISTS price numeric(10, 2);
ALTER TABLE shift_inventory_snapshots ADD COLUMN IF NOT EXISTS item_name text;
ALTER TABLE shift_inventory_snapshots ADD COLUMN IF NOT EXISTS unit text;

-- Index for quickly finding active shifts per venue
CREATE INDEX IF NOT EXISTS idx_shifts_venue_status ON shifts(venue_id, status);

-- Comments
COMMENT ON COLUMN shifts.starting_money IS 'Cash in register at start of shift';
COMMENT ON COLUMN shifts.total_money IS 'Actual cash counted at end of shift';
COMMENT ON COLUMN shifts.cost IS 'Value of non-paying consumption (e.g. manager drinks) entered manually';
COMMENT ON COLUMN shifts.expected_money IS 'Calculated revenue from items sold during the shift';
COMMENT ON COLUMN shifts.opened_by_user_id IS 'Auth user who opened the shift';
COMMENT ON COLUMN shifts.opened_by_name IS 'Display name of user who opened the shift';
COMMENT ON COLUMN shift_inventory_snapshots.price IS 'Item price at time of snapshot';
COMMENT ON COLUMN shift_inventory_snapshots.item_name IS 'Item name at time of snapshot (denormalized)';
COMMENT ON COLUMN shift_inventory_snapshots.unit IS 'Item unit at time of snapshot (denormalized)';
