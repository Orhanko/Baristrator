-- Per-venue list order for manager home tab (scoped by location + inventory_type).

ALTER TABLE inventory_items
  ADD COLUMN IF NOT EXISTS display_order integer NOT NULL DEFAULT 0;

COMMENT ON COLUMN inventory_items.display_order IS
  'Sort position within (venue_id, location, inventory_type); lower values appear first.';

-- Backfill from creation time so current chronological default is preserved per group.
UPDATE inventory_items AS i
SET display_order = s.rn
FROM (
  SELECT
    id,
    (ROW_NUMBER() OVER (
      PARTITION BY venue_id, location, inventory_type
      ORDER BY created_at
    ) - 1)::integer AS rn
  FROM inventory_items
) AS s
WHERE i.id = s.id;
