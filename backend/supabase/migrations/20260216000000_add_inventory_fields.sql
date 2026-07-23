-- ============================================================================
-- Add Inventory Fields: price, inventory_type, location
-- ============================================================================

-- Add price field for sellable items
ALTER TABLE inventory_items ADD COLUMN IF NOT EXISTS price numeric(10, 2);

-- Add inventory_type enum
DO $$ BEGIN
  CREATE TYPE inventory_type_enum AS ENUM ('sellable', 'consumable');
EXCEPTION
  WHEN duplicate_object THEN null;
END $$;

-- Add inventory_type column
ALTER TABLE inventory_items ADD COLUMN IF NOT EXISTS inventory_type inventory_type_enum;

-- Add location enum
DO $$ BEGIN
  CREATE TYPE location_enum AS ENUM ('bar', 'storage');
EXCEPTION
  WHEN duplicate_object THEN null;
END $$;

-- Add location column with default 'bar'
ALTER TABLE inventory_items ADD COLUMN IF NOT EXISTS location location_enum DEFAULT 'bar';

-- Add comment explaining the fields
COMMENT ON COLUMN inventory_items.price IS 'Selling price for sellable items. NULL for consumables.';
COMMENT ON COLUMN inventory_items.inventory_type IS 'Type of inventory: sellable (has price, included in shift calculation) or consumable (no price, not included in calculation)';
COMMENT ON COLUMN inventory_items.location IS 'Physical location of the item: bar or storage';
