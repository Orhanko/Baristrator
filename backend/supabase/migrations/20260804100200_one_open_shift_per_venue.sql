-- ============================================================================
-- Fix #5: enforce one open shift per venue in the database
-- ============================================================================
-- "Only one shift may be in progress at a time" was enforced only in Dart.
-- Two devices opening a shift simultaneously (or one double-tap on a slow
-- connection) creates two in_progress rows, after which the app's
-- getActiveShift() — which uses maybeSingle() — throws PGRST116 and the shift
-- screen breaks until someone repairs the data by hand. Sales recorded in that
-- window may also attach to the wrong shift.
--
-- A partial unique index converts silent data corruption into a clean,
-- immediate error on the second insert.
--
-- Safety: verified against a full production data replica — no venue currently
-- has more than one in_progress shift, so this index builds without conflict.
-- The guard below re-checks at apply time and fails with an actionable message
-- rather than a bare index-build error if that has changed since.

DO $$
DECLARE
  v_dupes text;
BEGIN
  SELECT string_agg(venue_id::text || ' (' || c || ' open shifts)', ', ')
  INTO v_dupes
  FROM (
    SELECT venue_id, count(*) AS c
    FROM public.shifts
    WHERE status = 'in_progress'
    GROUP BY venue_id
    HAVING count(*) > 1
  ) d;

  IF v_dupes IS NOT NULL THEN
    RAISE EXCEPTION
      'Cannot enforce one-open-shift-per-venue: these venues already have multiple in_progress shifts: %. Close or cancel the extra shifts, then re-run this migration.', v_dupes;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS shifts_one_in_progress_per_venue
  ON public.shifts (venue_id)
  WHERE status = 'in_progress';

COMMENT ON INDEX public.shifts_one_in_progress_per_venue IS
  'At most one in_progress shift per venue; the app assumes this (getActiveShift uses maybeSingle).';
