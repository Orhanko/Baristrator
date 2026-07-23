-- ============================================================================
-- Shift: allow opener to designate who can close the shift
-- ============================================================================
-- Adds close_shift_allowed_user_id and close_shift_allowed_user_name so the
-- user who opened the shift can grant another venue member (employee or
-- manager) the right to close it.

ALTER TABLE shifts
  ADD COLUMN IF NOT EXISTS close_shift_allowed_user_id uuid REFERENCES auth.users(id);
ALTER TABLE shifts
  ADD COLUMN IF NOT EXISTS close_shift_allowed_user_name text;

COMMENT ON COLUMN shifts.close_shift_allowed_user_id IS 'User (employee or manager) allowed by the opener to close this shift';
COMMENT ON COLUMN shifts.close_shift_allowed_user_name IS 'Display name of the user allowed to close';

-- RLS: when status is in_progress, opener OR designated closer can update (close)
DROP POLICY IF EXISTS "Venue members can update shifts only opener can complete" ON shifts;

CREATE POLICY "Venue members can update shifts opener or allowed can complete"
  ON shifts
  FOR UPDATE
  USING (
    is_venue_member(venue_id)
    AND (
      opened_by_user_id = auth.uid()
      OR close_shift_allowed_user_id = auth.uid()
      OR status IS DISTINCT FROM 'in_progress'
    )
  );

COMMENT ON POLICY "Venue members can update shifts opener or allowed can complete" ON shifts IS
  'When status is in_progress, the opener or the user in close_shift_allowed_user_id can update (close) the shift. Otherwise any venue member can update (e.g. notes).';
