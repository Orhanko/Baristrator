-- Retention: delete completed/cancelled shifts older than 7 days (all venues).
-- Cascades remove shift_sales, shift_inventory_snapshots, shift_costs.
-- Never touches in_progress or scheduled shifts.
-- pg_cron is created by 20260412120000_inventory_logs_retention_7_days.sql; do not
-- repeat CREATE EXTENSION here (remote: ERROR dependent privileges exist).

GRANT USAGE ON SCHEMA cron TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA cron TO postgres;

CREATE OR REPLACE FUNCTION public.purge_shifts_older_than_7_days()
RETURNS integer
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  WITH deleted AS (
    DELETE FROM public.shifts s
    WHERE s.status IN ('completed', 'cancelled')
      AND coalesce(s.end_time, s.updated_at, s.start_time)
        < (now() - interval '7 days')
    RETURNING 1
  )
  SELECT coalesce((SELECT count(*)::int FROM deleted), 0);
$$;

COMMENT ON FUNCTION public.purge_shifts_older_than_7_days() IS
  'Deletes completed/cancelled shifts whose end/update/start time is older than 7 days; CASCADE removes sales, snapshots, costs.';

REVOKE ALL ON FUNCTION public.purge_shifts_older_than_7_days() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.purge_shifts_older_than_7_days() TO postgres;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN (SELECT jobid FROM cron.job WHERE jobname = 'shifts-history-purge-7d')
  LOOP
    PERFORM cron.unschedule(r.jobid);
  END LOOP;
END;
$$;

-- 03:30 UTC daily (after inventory_logs job at 03:15)
SELECT cron.schedule(
  'shifts-history-purge-7d',
  '30 3 * * *',
  $$SELECT public.purge_shifts_older_than_7_days();$$
);
