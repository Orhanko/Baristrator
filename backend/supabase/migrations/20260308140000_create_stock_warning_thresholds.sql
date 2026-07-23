CREATE TABLE stock_warning_thresholds (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  venue_id UUID NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  unit TEXT NOT NULL,
  low_stock_min DOUBLE PRECISION NOT NULL DEFAULT 0,
  low_stock_max DOUBLE PRECISION NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(venue_id, unit)
);

ALTER TABLE stock_warning_thresholds ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read stock warning thresholds"
  ON stock_warning_thresholds FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Authenticated users can insert stock warning thresholds"
  ON stock_warning_thresholds FOR INSERT
  TO authenticated
  WITH CHECK (true);

CREATE POLICY "Authenticated users can update stock warning thresholds"
  ON stock_warning_thresholds FOR UPDATE
  TO authenticated
  USING (true);
