-- Enable Supabase Realtime on public.venues table
-- This ensures UPDATEs on venues are published to the `supabase_realtime` publication,
-- which is what Supabase Realtime uses under the hood.

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'venues'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.venues;
  END IF;
END;
$$;

