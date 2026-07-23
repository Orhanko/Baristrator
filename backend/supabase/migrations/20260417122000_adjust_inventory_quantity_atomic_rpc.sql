-- Atomic inventory quantity adjustment to prevent lost updates across devices.
-- Applies a delta (positive or negative) and optionally enforces a minimum quantity.
-- Returns the updated current_quantity.

CREATE OR REPLACE FUNCTION public.adjust_inventory_quantity_atomic(
  p_item_id uuid,
  p_delta numeric,
  p_min_quantity numeric DEFAULT 0
)
RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  v_new_qty numeric;
BEGIN
  IF p_delta IS NULL OR p_delta = 0 THEN
    RAISE EXCEPTION 'Neispravna količina';
  END IF;

  UPDATE public.inventory_items
  SET
    current_quantity = current_quantity + p_delta,
    updated_at = now()
  WHERE id = p_item_id
    AND (current_quantity + p_delta) >= p_min_quantity
  RETURNING current_quantity INTO v_new_qty;

  IF v_new_qty IS NULL THEN
    RAISE EXCEPTION 'Nedovoljno zaliha';
  END IF;

  RETURN v_new_qty;
END;
$$;

