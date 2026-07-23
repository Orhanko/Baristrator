-- ============================================================================
-- Serving Options for Liquid Inventory Items
-- ============================================================================
-- Items sold by volume (unit = 'L') need predefined serving sizes.
-- E.g. a bottle of whiskey (1 L) can be sold as 0.03 L, 0.05 L, 0.1 L pours,
-- each with its own price. Stock is tracked in liters; sales deduct
-- serving_size from the parent item's current_quantity.

CREATE TABLE IF NOT EXISTS inventory_serving_options (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  inventory_item_id uuid NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
  label text NOT NULL,
  serving_size numeric(10, 4) NOT NULL,
  price numeric(10, 2) NOT NULL,
  sort_order int NOT NULL DEFAULT 0,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_serving_options_item
  ON inventory_serving_options(inventory_item_id);

-- Comments
COMMENT ON TABLE inventory_serving_options
  IS 'Predefined pour/serving sizes for liquid inventory items sold by volume';
COMMENT ON COLUMN inventory_serving_options.label
  IS 'Display label, e.g. "0.03 L", "Shot", "Glass"';
COMMENT ON COLUMN inventory_serving_options.serving_size
  IS 'Volume per serving in the parent item unit (liters)';
COMMENT ON COLUMN inventory_serving_options.price
  IS 'Selling price for one serving';
COMMENT ON COLUMN inventory_serving_options.sort_order
  IS 'Display order (ascending)';

-- Enable RLS
ALTER TABLE inventory_serving_options ENABLE ROW LEVEL SECURITY;

-- Policies: mirror inventory_items access via the parent item's venue
CREATE POLICY "System admins can manage serving options"
  ON inventory_serving_options FOR ALL
  USING (is_system_admin());

CREATE POLICY "Venue members can view serving options"
  ON inventory_serving_options FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_member(i.venue_id)
    )
  );

CREATE POLICY "Venue members can insert serving options"
  ON inventory_serving_options FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_member(i.venue_id)
    )
  );

CREATE POLICY "Venue members can update serving options"
  ON inventory_serving_options FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_member(i.venue_id)
    )
  );

CREATE POLICY "Venue members can delete serving options"
  ON inventory_serving_options FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_member(i.venue_id)
    )
  );
