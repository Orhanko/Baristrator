-- ============================================================================
-- Managers can always close any shift; employees still restricted to opener or
-- designated "who can close" user.
-- ============================================================================

-- Helper: true if current user is a manager for the given venue
CREATE OR REPLACE FUNCTION is_venue_manager(venue_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM memberships
    WHERE user_id = auth.uid()
      AND memberships.venue_id = is_venue_manager.venue_id
      AND active = true
      AND role = 'manager'
  );
END;
$$;

COMMENT ON FUNCTION is_venue_manager(uuid) IS 'True if the current user has an active manager membership for the venue';

-- RLS: allow managers to update (close) in_progress shifts too
DROP POLICY IF EXISTS "Venue members can update shifts opener or allowed can complete" ON shifts;

CREATE POLICY "Venue members can update shifts opener allowed or manager can complete"
  ON shifts
  FOR UPDATE
  USING (
    is_venue_member(venue_id)
    AND (
      opened_by_user_id = auth.uid()
      OR close_shift_allowed_user_id = auth.uid()
      OR is_venue_manager(venue_id)
      OR status IS DISTINCT FROM 'in_progress'
    )
  );

COMMENT ON POLICY "Venue members can update shifts opener allowed or manager can complete" ON shifts IS
  'When status is in_progress: opener, designated closer, or any venue manager can update (close). Otherwise any venue member can update (e.g. notes).';
