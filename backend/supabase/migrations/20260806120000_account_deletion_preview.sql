-- ============================================================================
-- Self-service account deletion, part 1: classification and read-only preview
-- ============================================================================
-- account_deletion_classify() answers the only two questions this feature
-- turns on — is this user the last manager of this venue, and is a shift open
-- that blocks them — once, for every caller. delete_own_account_data() (part 2)
-- calls the very same helper inside its transaction. Nothing may re-derive
-- these rules: a preview that disagrees with the enforcement either promises a
-- deletion that then refuses, or refuses one that would have succeeded.
--
-- The two preview entry points differ only in where the user id comes from:
--   * account_deletion_preview_for(uuid) — for the delete-own-account Edge
--     Function, which runs as service_role and therefore has no auth.uid().
--   * account_deletion_preview()         — for clients, supplying auth.uid().
--
-- Both previews are advisory. The binding checks are the ones part 2 runs
-- inside the deleting transaction.

CREATE OR REPLACE FUNCTION public.account_deletion_classify(p_user_id uuid)
RETURNS TABLE (
  venue_id uuid,
  venue_name text,
  is_last_manager boolean,
  employee_count integer,
  blocker_code text,
  blocker_holder text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT
    m.venue_id,
    v.name,
    lm.is_last,
    CASE WHEN lm.is_last THEN ec.cnt ELSE 0 END,
    CASE
      -- Deleting the venue takes everyone's open shift with it, so any open
      -- shift blocks the last manager, not only their own.
      WHEN lm.is_last AND vs.holder IS NOT NULL THEN 'active_shift_venue'
      -- The venue survives, so only the caller's own open shift matters.
      WHEN NOT lm.is_last AND os.own_open THEN 'active_shift_own'
      ELSE NULL
    END,
    CASE WHEN lm.is_last THEN vs.holder ELSE NULL END
  FROM public.memberships m
  JOIN public.venues v ON v.id = m.venue_id
  CROSS JOIN LATERAL (
    SELECT m.role = 'manager'
       AND (SELECT count(*)
              FROM public.memberships mm
             WHERE mm.venue_id = m.venue_id
               AND mm.role = 'manager'
               AND mm.active) = 1 AS is_last
  ) lm
  CROSS JOIN LATERAL (
    SELECT count(*)::integer AS cnt
      FROM public.memberships me
     WHERE me.venue_id = m.venue_id
       AND me.role <> 'manager'
       AND me.active
  ) ec
  -- LEFT JOIN, not CROSS: this subquery returns no row when no shift is open,
  -- and a CROSS JOIN would then drop the venue from the result entirely.
  LEFT JOIN LATERAL (
    SELECT coalesce(m2.full_name, 'Nepoznato') AS holder
      FROM public.shifts s
      LEFT JOIN public.memberships m2
        ON m2.user_id = s.opened_by_user_id
       AND m2.venue_id = s.venue_id
     WHERE s.venue_id = m.venue_id
       AND s.status = 'in_progress'
     LIMIT 1
  ) vs ON true
  CROSS JOIN LATERAL (
    SELECT EXISTS (
      SELECT 1
        FROM public.shifts s2
       WHERE s2.venue_id = m.venue_id
         AND s2.status = 'in_progress'
         AND s2.opened_by_user_id = p_user_id
    ) AS own_open
  ) os
  WHERE m.user_id = p_user_id
    AND m.active;
$$;

CREATE OR REPLACE FUNCTION public.account_deletion_preview_for(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_mode text := 'self';
  v_venues jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
  r record;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'invalid_request' USING ERRCODE = 'P0001';
  END IF;

  FOR r IN SELECT * FROM public.account_deletion_classify(p_user_id) LOOP
    IF r.is_last_manager THEN
      v_mode := 'venue_cascade';
      v_venues := v_venues || jsonb_build_object(
        'id', r.venue_id,
        'name', r.venue_name,
        'employee_count', r.employee_count
      );
    END IF;

    IF r.blocker_code IS NOT NULL THEN
      -- strip_nulls keeps shift_holder off the active_shift_own blocker.
      v_blockers := v_blockers || jsonb_strip_nulls(jsonb_build_object(
        'code', r.blocker_code,
        'venue_name', r.venue_name,
        'shift_holder', r.blocker_holder
      ));
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'mode', v_mode,
    'blockers', v_blockers,
    'venues', v_venues
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.account_deletion_preview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = 'P0001';
  END IF;
  RETURN public.account_deletion_preview_for(auth.uid());
END;
$$;

-- The helper is reachable by no client role. Its callers are SECURITY DEFINER
-- and therefore execute it as the owner, so revoking it everywhere costs
-- nothing and keeps the raw classification off the public API.
REVOKE ALL ON FUNCTION public.account_deletion_classify(uuid)
  FROM public, anon, authenticated;

REVOKE ALL ON FUNCTION public.account_deletion_preview_for(uuid)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.account_deletion_preview_for(uuid) TO service_role;

REVOKE ALL ON FUNCTION public.account_deletion_preview() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.account_deletion_preview() TO authenticated;

COMMENT ON FUNCTION public.account_deletion_classify(uuid) IS
  'Single source of truth for account-deletion rules: per active membership, whether the user is the venue''s last manager and which open shift (if any) blocks deletion. Called by both the preview functions and delete_own_account_data().';

COMMENT ON FUNCTION public.account_deletion_preview() IS
  'Read-only summary of what deleting the calling user''s account would do. Drives the confirmation sheet; the binding checks are in delete_own_account_data().';

COMMENT ON FUNCTION public.account_deletion_preview_for(uuid) IS
  'service_role variant of account_deletion_preview(), for the delete-own-account Edge Function, which has no auth.uid().';
