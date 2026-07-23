-- Enable Realtime on memberships so clients can receive DELETE events when
-- their membership is removed (e.g. employee deleted by manager).
-- REPLICA IDENTITY FULL is required so DELETE events include the full old row
-- (for the client to check oldRecord.user_id).

ALTER TABLE public.memberships REPLICA IDENTITY FULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'memberships'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.memberships;
  END IF;
END;
$$;
