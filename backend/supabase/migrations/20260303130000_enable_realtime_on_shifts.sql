-- Enable Supabase Realtime on public.shifts table
-- So that INSERT/UPDATE/DELETE on shifts are broadcast to clients.
-- Required for live shift status (open/closed) and tab bar badge across devices.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'shifts'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.shifts;
  END IF;
END;
$$;
