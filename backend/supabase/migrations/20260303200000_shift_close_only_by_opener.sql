-- Restrict closing shifts: only the user who opened the shift can set status to 'completed'.
-- Venue members can still update other fields on shifts that are already completed/cancelled.

DROP POLICY IF EXISTS "Venue members can update shifts" ON shifts;

CREATE POLICY "Venue members can update shifts only opener can complete"
  ON shifts
  FOR UPDATE
  USING (
    is_venue_member(venue_id)
    AND (
      opened_by_user_id = auth.uid()
      OR status IS DISTINCT FROM 'in_progress'
    )
  );

COMMENT ON POLICY "Venue members can update shifts only opener can complete" ON shifts IS
  'When status is in_progress, only the user who opened the shift (opened_by_user_id) can update it (i.e. close it). When status is already completed/cancelled, any venue member can update (e.g. notes).';
