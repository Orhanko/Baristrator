-- ============================================================================
-- Create Shift Sales Table
-- ============================================================================
-- Tracks individual item removals (sales) during a shift.
-- Used to calculate expected money instead of start/end snapshot comparison,
-- which fails when items are both added (delivery) and sold in the same shift.

CREATE TABLE IF NOT EXISTS shift_sales (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES shifts(id) ON DELETE CASCADE,
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  inventory_item_id uuid NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
  item_name text NOT NULL,
  quantity numeric(10, 2) NOT NULL,
  price numeric(10, 2) NOT NULL,
  unit text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_shift_sales_shift_id ON shift_sales(shift_id);
CREATE INDEX IF NOT EXISTS idx_shift_sales_venue_id ON shift_sales(venue_id);

-- Comments
COMMENT ON TABLE shift_sales IS 'Records each individual item removal (sale) during an active shift';
COMMENT ON COLUMN shift_sales.quantity IS 'Number of items removed/sold (always positive)';
COMMENT ON COLUMN shift_sales.price IS 'Price per unit at time of sale';

-- Enable RLS
ALTER TABLE shift_sales ENABLE ROW LEVEL SECURITY;

-- System admins full access
CREATE POLICY "System admins can view all shift sales"
  ON shift_sales FOR SELECT USING (is_system_admin());

CREATE POLICY "System admins can insert shift sales"
  ON shift_sales FOR INSERT WITH CHECK (is_system_admin());

-- Venue members can view/insert sales for their venue
CREATE POLICY "Venue members can view venue shift sales"
  ON shift_sales FOR SELECT USING (is_venue_member(venue_id));

CREATE POLICY "Venue members can insert venue shift sales"
  ON shift_sales FOR INSERT WITH CHECK (is_venue_member(venue_id));
