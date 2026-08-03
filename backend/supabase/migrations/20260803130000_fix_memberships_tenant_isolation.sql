-- ============================================================================
-- Fix tenant isolation on memberships
-- ============================================================================
-- 1. The INSERT policy from 20260218000002 allowed ANY authenticated user to
--    insert an employee membership into ANY venue (cross-tenant privilege
--    escalation). The original venue-scoped policy (20260218000001) failed
--    because it queried memberships from inside a memberships policy, which
--    recurses. is_venue_manager() is SECURITY DEFINER, so it bypasses RLS and
--    is safe to call here.
-- 2. The SELECT policy "Users can view manager memberships for permission
--    checks" exposed every manager's name/email/phone across all venues to
--    unauthenticated clients. Policy helper functions are SECURITY DEFINER and
--    never needed it; venue team lists are covered by "Venue members can view
--    venue memberships" (initial schema).

DROP POLICY IF EXISTS "Managers can insert employee memberships for their venue" ON memberships;

CREATE POLICY "Managers can insert employee memberships for their venue"
  ON memberships
  FOR INSERT
  TO authenticated
  WITH CHECK (
    role = 'employee'
    AND (SELECT public.is_venue_manager(memberships.venue_id))
  );

COMMENT ON POLICY "Managers can insert employee memberships for their venue" ON memberships
IS 'Only active managers of the target venue may insert employee memberships. Normal employee creation goes through the create-employee Edge Function (service role).';

DROP POLICY IF EXISTS "Users can view manager memberships for permission checks" ON memberships;
