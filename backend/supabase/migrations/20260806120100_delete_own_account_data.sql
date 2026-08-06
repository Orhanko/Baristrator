-- ============================================================================
-- Self-service account deletion, part 2: the transactional delete
-- ============================================================================
-- Everything the delete-own-account Edge Function cannot do atomically happens
-- here. The function returns the auth.users rows the caller must then remove
-- through the admin API, which cannot participate in this transaction.
--
-- Why the preconditions are re-checked here rather than only in the Edge
-- Function: checking "no shift is open" over there and deleting over here
-- leaves a time-of-check/time-of-use gap in which an employee can start a shift
-- that is then destroyed underneath them. Inside this transaction that cannot
-- happen.
--
-- SECURITY: this bypasses RLS and can destroy an entire venue, so it is
-- deliberately NOT reachable by authenticated clients through PostgREST. Only
-- service_role — that is, the Edge Function, after it has re-verified the
-- caller's password — may execute it. Because service_role has no auth.uid(),
-- the caller arrives as p_user_id, which the Edge Function derives from the
-- verified JWT and never from the request body.

CREATE OR REPLACE FUNCTION public.delete_own_account_data(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_mode text := 'self';
  v_cascade_venue_ids uuid[] := '{}';
  v_leave_venue_ids uuid[] := '{}';
  v_auth_ids uuid[] := '{}';
  r record;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'invalid_request' USING ERRCODE = 'P0001';
  END IF;

  -- Hold the caller's membership rows for the rest of the transaction, so a
  -- concurrent role change cannot flip the last-manager verdict between
  -- classification and the deletes below.
  PERFORM 1
  FROM public.memberships
  WHERE user_id = p_user_id
    AND active
  FOR UPDATE;

  -- Pass 1: classify every venue and refuse outright if anything blocks.
  -- account_deletion_classify() is the same helper the preview uses — the
  -- rules live in exactly one place, and this call runs inside the deleting
  -- transaction, which is what makes the verdict binding rather than advisory.
  FOR r IN SELECT * FROM public.account_deletion_classify(p_user_id) LOOP
    IF r.blocker_code IS NOT NULL THEN
      RAISE EXCEPTION '%', r.blocker_code
        USING ERRCODE = 'P0001', DETAIL = coalesce(r.blocker_holder, '');
    END IF;

    IF r.is_last_manager THEN
      v_mode := 'venue_cascade';
      v_cascade_venue_ids := v_cascade_venue_ids || r.venue_id;
    ELSE
      v_leave_venue_ids := v_leave_venue_ids || r.venue_id;
    END IF;
  END LOOP;

  -- Pass 2: act. Nothing above this line has written anything.

  IF array_length(v_cascade_venue_ids, 1) IS NOT NULL THEN
    -- Collect the auth users to remove BEFORE the venue delete cascades their
    -- memberships away. Anyone who also belongs to a surviving venue keeps
    -- their account and loses only this membership — the rule delete-venue
    -- already applies.
    SELECT coalesce(array_agg(DISTINCT m.user_id), '{}')
    INTO v_auth_ids
    FROM public.memberships m
    WHERE m.venue_id = ANY(v_cascade_venue_ids)
      AND m.user_id IS NOT NULL
      AND m.user_id <> p_user_id
      AND NOT EXISTS (
        SELECT 1
        FROM public.memberships m2
        WHERE m2.user_id = m.user_id
          AND NOT (m2.venue_id = ANY(v_cascade_venue_ids))
      );

    -- All 11 venue-scoped foreign keys are ON DELETE CASCADE, so this single
    -- statement removes every tenant row belonging to these venues.
    DELETE FROM public.venues WHERE id = ANY(v_cascade_venue_ids);
  END IF;

  -- inventory_logs is the only table holding a personal name (employee_name).
  -- Hard-delete the caller's rows everywhere; rows inside cascaded venues are
  -- already gone, so no venue filter is needed.
  DELETE FROM public.inventory_logs WHERE created_by = p_user_id;

  IF array_length(v_leave_venue_ids, 1) IS NOT NULL THEN
    DELETE FROM public.memberships
    WHERE user_id = p_user_id
      AND venue_id = ANY(v_leave_venue_ids);
  END IF;

  -- These three columns reference auth.users with no ON DELETE clause, so the
  -- auth user cannot be removed until they are cleared. Completed shifts keep
  -- their financial rows; only the attribution is dropped.
  UPDATE public.shifts SET opened_by_user_id = NULL
   WHERE opened_by_user_id = p_user_id;
  UPDATE public.shifts SET close_shift_allowed_user_id = NULL
   WHERE close_shift_allowed_user_id = p_user_id;
  UPDATE public.memberships SET invited_by = NULL
   WHERE invited_by = p_user_id;

  RETURN jsonb_build_object(
    'mode', v_mode,
    'deleted_venue_ids', to_jsonb(v_cascade_venue_ids),
    'auth_user_ids_to_delete', to_jsonb(v_auth_ids),
    'self_user_id', p_user_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account_data(uuid)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.delete_own_account_data(uuid) TO service_role;

COMMENT ON FUNCTION public.delete_own_account_data(uuid) IS
  'Transactionally deletes the given user''s data, cascading the whole venue when they are its last manager. service_role only — the delete-own-account Edge Function calls it after re-verifying the caller''s password.';
