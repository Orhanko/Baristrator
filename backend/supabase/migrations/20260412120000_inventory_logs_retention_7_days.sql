-- Automatic retention: delete inventory_logs older than 7 days (all venues).
-- Uses pg_cron; see https://supabase.com/docs/guides/cron/install

CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;

GRANT USAGE ON SCHEMA cron TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA cron TO postgres;

CREATE OR REPLACE FUNCTION public.purge_inventory_logs_older_than_7_days()
RETURNS integer
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH deleted AS (
    DELETE FROM public.inventory_logs
    WHERE created_at < (now() - interval '7 days')
    RETURNING 1
  )
  SELECT coalesce((SELECT count(*)::int FROM deleted), 0);
$$;

COMMENT ON FUNCTION public.purge_inventory_logs_older_than_7_days() IS
  'Deletes inventory_logs with created_at older than 7 days (all venues). Runs via pg_cron.';

REVOKE ALL ON FUNCTION public.purge_inventory_logs_older_than_7_days() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.purge_inventory_logs_older_than_7_days() TO postgres;

-- Remove prior job if re-running migration (e.g. db reset)
DO $$
DECLARE
  r record;
BEGIN
  FOR r IN (SELECT jobid FROM cron.job WHERE jobname = 'inventory-logs-purge-7d')
  LOOP
    PERFORM cron.unschedule(r.jobid);
  END LOOP;
END;
$$;

SELECT cron.schedule(
  'inventory-logs-purge-7d',
  '15 3 * * *',
  $$SELECT public.purge_inventory_logs_older_than_7_days();$$
);
