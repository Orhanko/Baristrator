-- Atomic "sell serving" helper to prevent overselling across devices.
-- Decrements inventory_items.current_quantity only if enough stock exists.
-- Returns the updated current_quantity.

CREATE OR REPLACE FUNCTION public.sell_serving_atomic(
  p_item_id uuid,
  p_serving_size numeric
)
RETURNS numeric
LANGUAGE plpgsql
AS $$
DECLARE
  v_new_qty numeric;
BEGIN
  IF p_serving_size IS NULL OR p_serving_size <= 0 THEN
    RAISE EXCEPTION 'Neispravna količina';
  END IF;

  UPDATE public.inventory_items
  SET
    current_quantity = current_quantity - p_serving_size,
    updated_at = now()
  WHERE id = p_item_id
    AND current_quantity >= p_serving_size
  RETURNING current_quantity INTO v_new_qty;

  IF v_new_qty IS NULL THEN
    RAISE EXCEPTION 'Nedovoljno zaliha za točenje';
  END IF;

  RETURN v_new_qty;
END;
$$;

