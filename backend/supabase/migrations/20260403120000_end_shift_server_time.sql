-- Close shift with end_time = now() on the server (timestamptz UTC), same rationale as start_time.
-- updated_at is set by trigger update_shifts_updated_at.

CREATE OR REPLACE FUNCTION public.end_shift_at_server_time(
  p_shift_id uuid,
  p_total_money numeric,
  p_cost numeric,
  p_expected_money numeric
)
RETURNS shifts
LANGUAGE sql
SECURITY INVOKER
SET search_path = public
AS $$
  UPDATE public.shifts
  SET
    end_time = now(),
    status = 'completed',
    total_money = p_total_money,
    cost = p_cost,
    expected_money = p_expected_money
  WHERE id = p_shift_id
    AND status = 'in_progress'
  RETURNING *;
$$;

COMMENT ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) IS
  'Sets end_time and financial fields using DB now(); updated_at is set by trigger';

GRANT EXECUTE ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) TO authenticated;
GRANT EXECUTE ON FUNCTION public.end_shift_at_server_time(uuid, numeric, numeric, numeric) TO service_role;
