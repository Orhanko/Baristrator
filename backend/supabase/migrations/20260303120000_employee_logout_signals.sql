-- Table used to signal a specific user to log out (e.g. before deleting them).
-- Manager calls logout-employee Edge Function → INSERT here → client receives
-- Realtime INSERT and shows "account deleted" dialog + logout. Then after 1–2s
-- manager calls delete-employee to remove the user from DB and auth.

CREATE TABLE IF NOT EXISTS public.employee_logout_signals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.employee_logout_signals ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read their own logout signals"
  ON public.employee_logout_signals
  FOR SELECT
  USING (auth.uid() = user_id);

-- Only service role inserts (via Edge Function). No INSERT policy for anon/authenticated.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'employee_logout_signals'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.employee_logout_signals;
  END IF;
END;
$$;
