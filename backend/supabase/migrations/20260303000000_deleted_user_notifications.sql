-- Table used to notify a user (via Realtime) that their account was deleted.
-- The delete-employee Edge Function inserts a row before calling auth.admin.deleteUser();
-- the client subscribes to INSERTs for their user_id and shows a dialog then logs out.

CREATE TABLE IF NOT EXISTS public.deleted_user_notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.deleted_user_notifications ENABLE ROW LEVEL SECURITY;

-- Users may only see notifications for their own user_id (so they can receive the Realtime event before being deleted)
CREATE POLICY "Users can read own deletion notification"
  ON public.deleted_user_notifications
  FOR SELECT
  USING (auth.uid() = user_id);

-- Only service role can insert (via Edge Function)
-- No policy for INSERT with auth.uid() so anon/authenticated cannot insert.

-- Add to Realtime publication so clients receive INSERT events
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'deleted_user_notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.deleted_user_notifications;
  END IF;
END;
$$;
