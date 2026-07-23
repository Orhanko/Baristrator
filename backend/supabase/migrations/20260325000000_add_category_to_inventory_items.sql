-- Add nullable category column to inventory_items.
-- Existing rows are intentionally left NULL (no retroactive categorisation).
ALTER TABLE inventory_items
  ADD COLUMN IF NOT EXISTS category text;
