-- ============================================================================
-- Fix #1: audit log may only be written by ACTIVE members of the venue
-- ============================================================================
-- The INSERT policy checked only that a membership row exists for the venue —
-- not that it is active, and (despite its name, "Managers can insert logs for
-- their venue") not that the user is a manager. Employees legitimately write
-- log rows for every stock movement, so the role check stays off; the real gap
-- is `active`: a DEACTIVATED employee could keep writing audit entries until
-- their account was fully deleted.
--
-- The policy is also renamed to describe what it actually does.
--
-- Not changed, deliberately:
--   * employee_name stays client-supplied. The server-set created_by column
--     (added 20260409120000) is the forensic record; employee_name is the
--     display label, and overriding it here would change how existing log
--     entries render in the app.
--   * Managers keep DELETE. The manager UI exposes log deletion
--     (logs_tab.dart:743) and removing the policy would break that feature.
--
-- Safety: verified against a full production data replica — 0 inactive
-- memberships exist, so no current user loses the ability to write logs.

DROP POLICY IF EXISTS "Managers can insert logs for their venue" ON public.inventory_logs;
DROP POLICY IF EXISTS "Active venue members can insert logs for their venue" ON public.inventory_logs;

CREATE POLICY "Active venue members can insert logs for their venue"
  ON public.inventory_logs
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT public.is_venue_member(inventory_logs.venue_id)));

COMMENT ON POLICY "Active venue members can insert logs for their venue" ON public.inventory_logs IS
  'Any ACTIVE member of the venue may append audit rows (employees log stock movements). is_venue_member() enforces active = true.';
