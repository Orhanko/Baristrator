-- Shift start must reflect the real instant in the database (UTC), not a value that
-- can be skewed by client timezone or ISO serialization. Clients omit start_time
-- on insert so Postgres applies now() (timestamptz).

ALTER TABLE public.shifts
  ALTER COLUMN start_time SET DEFAULT now();

COMMENT ON COLUMN public.shifts.start_time IS 'When the shift opened; prefer DB default now() on insert';
