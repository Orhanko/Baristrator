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
-- that is then destroyed underneath them.
--
-- Re-checking here is necessary but not sufficient — the same gap reopens
-- inside this function if classification reads rows that a concurrent session
-- can still change. The row locks taken before classification are what
-- actually close it; see the comment on them below.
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
  v_all_ids uuid[] := '{}';
  r record;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'invalid_request' USING ERRCODE = 'P0001';
  END IF;

  -- Lock everything classification is about to read, BEFORE reading it.
  --
  -- Two races have to be closed, and locking only the caller's own membership
  -- rows closes neither:
  --
  --   * A shift opened at a venue that is about to be cascaded. It commits
  --     after account_deletion_classify() has run, is therefore invisible to
  --     it, and DELETE FROM venues then destroys it underneath the person
  --     working it — exactly what the header of this file says cannot happen.
  --     Locking the *venue* row is what closes this: inserting a row that
  --     references a venue takes FOR KEY SHARE on that parent row, which
  --     conflicts with FOR UPDATE, so a concurrent shift-open blocks here
  --     until this transaction ends.
  --
  --   * A co-manager demoted or deactivated concurrently, which flips the
  --     last-manager verdict. Locking every membership row of these venues —
  --     not just the caller's — closes that one.
  --
  -- Note the ordering constraint: the set of cascading venues is not known
  -- until after classification, so this cannot lock only those. It locks every
  -- venue the caller actively belongs to, then classifies, then acts.
  PERFORM 1
  FROM public.venues v
  WHERE v.id IN (
    SELECT m.venue_id FROM public.memberships m
     WHERE m.user_id = p_user_id AND m.active
  )
  ORDER BY v.id
  FOR UPDATE;

  PERFORM 1
  FROM public.memberships mm
  WHERE mm.venue_id IN (
    SELECT m.venue_id FROM public.memberships m
     WHERE m.user_id = p_user_id AND m.active
  )
  ORDER BY mm.id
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
    -- memberships away.
    --
    -- Candidates are the *active* members of the venues being destroyed: their
    -- only reason to have an account was this venue, and it is going away.
    --
    -- The NOT EXISTS is deliberately NOT filtered by active, and the asymmetry
    -- is the point: any membership at a surviving venue — active or not —
    -- spares the account. A deactivated member of a venue that still exists is
    -- someone that venue may reactivate, and deleting their auth user would
    -- put them permanently out of reach.
    SELECT coalesce(array_agg(DISTINCT m.user_id), '{}')
    INTO v_auth_ids
    FROM public.memberships m
    WHERE m.venue_id = ANY(v_cascade_venue_ids)
      AND m.active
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

  -- Every auth.users row this deletion is responsible for removing: the caller,
  -- plus the members swept up by a venue cascade. EVERYTHING below this line
  -- operates on v_all_ids rather than p_user_id, and the assignment therefore
  -- has to happen here — after the cascade block, which is what populates
  -- v_auth_ids, and before the first statement that reads it.
  --
  -- On the self-only path v_auth_ids is empty, so v_all_ids is exactly
  -- {p_user_id} and every '= ANY(v_all_ids)' below behaves identically to the
  -- '= p_user_id' it replaced. Widening changes nothing when nothing is swept.
  --
  -- Two distinct reasons the caller alone is not enough, both resting on the
  -- same fact: a swept member is someone with no membership at a surviving
  -- venue, which does NOT mean they left no rows on one. Memberships are hard
  -- deleted elsewhere in this codebase without clearing what they leave behind,
  -- so "no membership here" and "no data here" are genuinely different states.
  --
  --   1. Correctness. Someone removed from another venue months ago still owns
  --      that venue's shifts through opened_by_user_id and
  --      close_shift_allowed_user_id, and may still be named as
  --      memberships.invited_by there. Those three columns reference auth.users
  --      with no ON DELETE clause, so leaving them set makes the Edge
  --      Function's admin delete fail with a foreign key violation — after this
  --      transaction has already committed and destroyed their memberships,
  --      which is what a retry would have to find them by. The account would be
  --      stranded for good.
  --
  --   2. The point of the feature. A swept member is having their account
  --      deleted just as surely as the caller is, so their personal data has to
  --      go with it. Scrubbing only the caller leaves a swept member's name in
  --      inventory_logs.employee_name and their name, email and phone on an
  --      employees row, at a venue that outlives them.
  --
  -- The name columns travel with the ids for the same reason: a cleared id
  -- beside a plain-text name defeats the point.
  v_all_ids := v_auth_ids || p_user_id;

  -- Four tables outside memberships carry a departing person's name or contact
  -- details on a venue that survives this deletion: inventory_logs.employee_name,
  -- shifts.opened_by_name, shifts.close_shift_allowed_user_name, and the
  -- employees row. Each is dealt with below, for every id in v_all_ids. Rows
  -- inside cascaded venues are already gone by this point, so none of these
  -- need a venue filter.

  -- inventory_logs carries employee_name. Hard-deleted rather than anonymised;
  -- these rows are purged after 7 days by purge_inventory_logs_older_than_7_days()
  -- regardless, so nothing durable is lost. created_by is ON DELETE SET NULL and
  -- so never blocks the auth delete — this statement is purely about the name.
  DELETE FROM public.inventory_logs WHERE created_by = ANY(v_all_ids);

  -- The employees row holds first_name, last_name, email and phone. Its
  -- user_id is ON DELETE SET NULL, so removing the auth user would strand the
  -- record with every one of those fields intact and no retention window to
  -- eventually clear it — and, because it is SET NULL rather than NO ACTION,
  -- it would do so silently, without the foreign key error that makes the
  -- shifts columns above announce themselves.
  --
  -- SCRUBBED IN PLACE, NOT DELETED, and the distinction matters: shifts
  -- .employee_id references employees(id) ON DELETE CASCADE, and shifts in
  -- turn cascades to shift_sales, shift_costs, shift_inventory_snapshots,
  -- shift_sale_adjustments and shift_starting_money_adjustments. Deleting the
  -- row would therefore take completed shifts and every financial record
  -- hanging off them with it, on a venue that survives — destroying exactly
  -- what the block below is written to preserve. employee_id is nullable and
  -- nothing currently writes it, so today the blast radius is empty; that is
  -- an accident of the current client, not a guarantee. Keeping the row keeps
  -- the FK target alive so nothing cascades.
  --
  -- first_name and last_name are NOT NULL, so they get the placeholder the app
  -- already displays for a missing name ('Nepoznato' — the same string the UI
  -- substitutes for the opened_by_name cleared above) rather than NULL. Every
  -- other identifying column is nulled outright. employee_number is left
  -- alone: it is a venue-assigned staff number, not personal data, and the
  -- venue's own records may reference it.
  --
  -- active is cleared too. The row survives only as an FK target; leaving it
  -- active would leave a nameless placeholder that any future staff-list
  -- feature would pick up and render as current staff. Nothing queries this
  -- table today, so this is a trap being disarmed before it is stepped on.
  UPDATE public.employees
     SET first_name = 'Nepoznato',
         last_name  = '',
         email      = NULL,
         phone      = NULL,
         user_id    = NULL,
         active     = false
   WHERE user_id = ANY(v_all_ids);

  IF array_length(v_leave_venue_ids, 1) IS NOT NULL THEN
    DELETE FROM public.memberships
    WHERE user_id = p_user_id
      AND venue_id = ANY(v_leave_venue_ids);
  END IF;

  -- These three columns reference auth.users with no ON DELETE clause, so the
  -- auth user cannot be removed until they are cleared. They are cleared for
  -- every id in v_all_ids, not just the caller -- see the comment on v_all_ids.
  --
  -- shifts also denormalises the person's name alongside two of those ids
  -- (the app writes opened_by_name when a shift is opened). Clearing only the
  -- id would leave the name sitting in plain text on a surviving venue's
  -- shifts, which defeats the point: a completed shift is kept for its
  -- financial figures, with nothing personally identifying attached.
  UPDATE public.shifts
     SET opened_by_user_id = NULL,
         opened_by_name = NULL
   WHERE opened_by_user_id = ANY(v_all_ids);
  UPDATE public.shifts
     SET close_shift_allowed_user_id = NULL,
         close_shift_allowed_user_name = NULL
   WHERE close_shift_allowed_user_id = ANY(v_all_ids);
  UPDATE public.memberships SET invited_by = NULL
   WHERE invited_by = ANY(v_all_ids);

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
