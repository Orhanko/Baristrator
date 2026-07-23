-- Add column so we can signal "log out this user" via venue UPDATE (same path as venue disable).
-- Edge Function appends user_id before deleting; clients subscribed to venue see UPDATE and log out.

ALTER TABLE public.venues
  ADD COLUMN IF NOT EXISTS pending_logout_user_ids uuid[] DEFAULT '{}';

COMMENT ON COLUMN public.venues.pending_logout_user_ids IS
  'User IDs to be logged out (e.g. deleted employee). Cleared after client receives UPDATE.';
