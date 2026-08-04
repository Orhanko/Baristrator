-- ============================================================================
-- Fix #3: constrain memberships.role and shifts.status to known values
-- ============================================================================
-- Neither column had a CHECK. A typo ('Manager' with a capital M) silently
-- produces a user for whom every RLS predicate returns false — they then land
-- on the manager dashboard, because AuthWrapper routes anything that is not
-- admin/employee to the manager shell by default, and watch every query fail.
-- Same class of problem for shifts.status, which the retention job and several
-- RPCs match on as an exact string.
--
-- The allowed sets are deliberately permissive: they include the legacy values
-- 'owner' and 'member' (the latter is still the column DEFAULT) so that
-- nothing which works today can start failing. The constraint's job here is to
-- catch typos and stray values, not to migrate the role vocabulary.
--
-- Safety: verified against a full production data replica — roles are only
-- 'manager' (5) and 'employee' (8); statuses are only 'completed' (14) and
-- 'in_progress' (2). Added NOT VALID then VALIDATE'd, so the constraint is
-- fully enforced; if unexpected data appeared since the check, the migration
-- fails cleanly without leaving a partially-applied state.

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'memberships_role_known') THEN
    ALTER TABLE public.memberships
      ADD CONSTRAINT memberships_role_known
      CHECK (role IN ('manager', 'employee', 'owner', 'member')) NOT VALID;
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'shifts_status_known') THEN
    ALTER TABLE public.shifts
      ADD CONSTRAINT shifts_status_known
      CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled')) NOT VALID;
  END IF;
END $$;

ALTER TABLE public.memberships VALIDATE CONSTRAINT memberships_role_known;
ALTER TABLE public.shifts VALIDATE CONSTRAINT shifts_status_known;

COMMENT ON CONSTRAINT memberships_role_known ON public.memberships IS
  'Guards against typo''d roles. The app only handles manager and employee; owner/member are legacy values retained so existing rows and the column default stay valid.';
