-- ============================================================================
-- Add bottle_size to inventory_items
-- ============================================================================
-- For liquid sellable items (unit = 'L'), stores the standard bottle/container
-- size in liters (e.g. 0.7, 1.0). Used as the default quantity in add-stock
-- and move-stock modals.

ALTER TABLE inventory_items
  ADD COLUMN IF NOT EXISTS bottle_size numeric(10, 4);

COMMENT ON COLUMN inventory_items.bottle_size
  IS 'Standard bottle/container size in liters for liquid sellable items. Used as default quantity for stock operations.';
