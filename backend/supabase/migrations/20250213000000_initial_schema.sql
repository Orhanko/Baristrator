-- ============================================================================
-- Baristrator Initial Schema Migration
-- Multi-tenant SaaS database for café/bar inventory and shift management
-- ============================================================================

-- Enable Row Level Security
ALTER DATABASE postgres SET row_security = on;

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Function to check if current user is a system admin
CREATE OR REPLACE FUNCTION is_system_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM system_admins
    WHERE user_id = auth.uid()
  );
END;
$$;

-- Function to check if current user is a member of a specific venue
CREATE OR REPLACE FUNCTION is_venue_member(venue_id uuid)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1
    FROM memberships
    WHERE user_id = auth.uid()
      AND memberships.venue_id = is_venue_member.venue_id
      AND active = true
  );
END;
$$;

-- ============================================================================
-- SYSTEM TABLES
-- ============================================================================

-- System administrators table
-- Users with system-wide administrative privileges
CREATE TABLE system_admins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  full_name text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Enable RLS on system_admins
ALTER TABLE system_admins ENABLE ROW LEVEL SECURITY;

-- System admins can view all system admins
CREATE POLICY "System admins can view all system admins"
  ON system_admins
  FOR SELECT
  USING (is_system_admin());

-- System admins can insert new system admins
CREATE POLICY "System admins can insert system admins"
  ON system_admins
  FOR INSERT
  WITH CHECK (is_system_admin());

-- System admins can update system admins
CREATE POLICY "System admins can update system admins"
  ON system_admins
  FOR UPDATE
  USING (is_system_admin());

-- System admins can delete system admins
CREATE POLICY "System admins can delete system admins"
  ON system_admins
  FOR DELETE
  USING (is_system_admin());

-- ============================================================================
-- TENANT TABLES (Multi-tenant via venue_id)
-- ============================================================================

-- Venues table
-- Represents individual café/bar locations (tenants)
CREATE TABLE venues (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  address text,
  city text,
  country text,
  phone text,
  email text,
  timezone text NOT NULL DEFAULT 'UTC',
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Enable RLS on venues
ALTER TABLE venues ENABLE ROW LEVEL SECURITY;

-- System admins have full access to all venues
CREATE POLICY "System admins can view all venues"
  ON venues
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert venues"
  ON venues
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update venues"
  ON venues
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete venues"
  ON venues
  FOR DELETE
  USING (is_system_admin());

-- Venue members can view their own venue
CREATE POLICY "Venue members can view their venue"
  ON venues
  FOR SELECT
  USING (is_venue_member(id));

-- Venue members can update their own venue
CREATE POLICY "Venue members can update their venue"
  ON venues
  FOR UPDATE
  USING (is_venue_member(id));

-- Memberships table
-- Links users to venues (many-to-many relationship)
CREATE TABLE memberships (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  role text NOT NULL DEFAULT 'member', -- 'owner', 'manager', 'member'
  active boolean NOT NULL DEFAULT true,
  invited_by uuid REFERENCES auth.users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(user_id, venue_id)
);

-- Enable RLS on memberships
ALTER TABLE memberships ENABLE ROW LEVEL SECURITY;

-- System admins have full access
CREATE POLICY "System admins can view all memberships"
  ON memberships
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert memberships"
  ON memberships
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update memberships"
  ON memberships
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete memberships"
  ON memberships
  FOR DELETE
  USING (is_system_admin());

-- Users can view their own memberships
CREATE POLICY "Users can view their own memberships"
  ON memberships
  FOR SELECT
  USING (auth.uid() = user_id);

-- Users can view memberships for venues they belong to
CREATE POLICY "Venue members can view venue memberships"
  ON memberships
  FOR SELECT
  USING (is_venue_member(venue_id));

-- Employees table
-- Staff members working at venues
CREATE TABLE employees (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL, -- Optional: employee may not have user account
  employee_number text,
  first_name text NOT NULL,
  last_name text NOT NULL,
  email text,
  phone text,
  position text, -- 'barista', 'bartender', 'manager', etc.
  hire_date date,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(venue_id, employee_number)
);

-- Enable RLS on employees
ALTER TABLE employees ENABLE ROW LEVEL SECURITY;

-- System admins have full access
CREATE POLICY "System admins can view all employees"
  ON employees
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert employees"
  ON employees
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update employees"
  ON employees
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete employees"
  ON employees
  FOR DELETE
  USING (is_system_admin());

-- Venue members can view employees in their venue
CREATE POLICY "Venue members can view venue employees"
  ON employees
  FOR SELECT
  USING (is_venue_member(venue_id));

-- Venue members can insert employees in their venue
CREATE POLICY "Venue members can insert employees"
  ON employees
  FOR INSERT
  WITH CHECK (is_venue_member(venue_id));

-- Venue members can update employees in their venue
CREATE POLICY "Venue members can update employees"
  ON employees
  FOR UPDATE
  USING (is_venue_member(venue_id));

-- Venue members can delete employees in their venue
CREATE POLICY "Venue members can delete employees"
  ON employees
  FOR DELETE
  USING (is_venue_member(venue_id));

-- Inventory items table
-- Products/ingredients tracked at each venue
CREATE TABLE inventory_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  name text NOT NULL,
  category text, -- 'coffee', 'syrups', 'milk', 'alcohol', 'food', etc.
  unit text NOT NULL DEFAULT 'unit', -- 'kg', 'L', 'unit', 'bottle', etc.
  current_quantity numeric(10, 2) NOT NULL DEFAULT 0,
  min_quantity numeric(10, 2) NOT NULL DEFAULT 0, -- Reorder threshold
  max_quantity numeric(10, 2),
  cost_per_unit numeric(10, 2),
  supplier text,
  barcode text,
  notes text,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Enable RLS on inventory_items
ALTER TABLE inventory_items ENABLE ROW LEVEL SECURITY;

-- System admins have full access
CREATE POLICY "System admins can view all inventory items"
  ON inventory_items
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert inventory items"
  ON inventory_items
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update inventory items"
  ON inventory_items
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete inventory items"
  ON inventory_items
  FOR DELETE
  USING (is_system_admin());

-- Venue members can view inventory items in their venue
CREATE POLICY "Venue members can view venue inventory items"
  ON inventory_items
  FOR SELECT
  USING (is_venue_member(venue_id));

-- Venue members can insert inventory items in their venue
CREATE POLICY "Venue members can insert inventory items"
  ON inventory_items
  FOR INSERT
  WITH CHECK (is_venue_member(venue_id));

-- Venue members can update inventory items in their venue
CREATE POLICY "Venue members can update inventory items"
  ON inventory_items
  FOR UPDATE
  USING (is_venue_member(venue_id));

-- Venue members can delete inventory items in their venue
CREATE POLICY "Venue members can delete inventory items"
  ON inventory_items
  FOR DELETE
  USING (is_venue_member(venue_id));

-- Shifts table
-- Work shifts at venues
CREATE TABLE shifts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  venue_id uuid NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
  employee_id uuid NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
  start_time timestamptz NOT NULL,
  end_time timestamptz,
  break_duration_minutes integer DEFAULT 0,
  notes text,
  status text NOT NULL DEFAULT 'scheduled', -- 'scheduled', 'in_progress', 'completed', 'cancelled'
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CHECK (end_time IS NULL OR end_time > start_time)
);

-- Enable RLS on shifts
ALTER TABLE shifts ENABLE ROW LEVEL SECURITY;

-- System admins have full access
CREATE POLICY "System admins can view all shifts"
  ON shifts
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert shifts"
  ON shifts
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update shifts"
  ON shifts
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete shifts"
  ON shifts
  FOR DELETE
  USING (is_system_admin());

-- Venue members can view shifts in their venue
CREATE POLICY "Venue members can view venue shifts"
  ON shifts
  FOR SELECT
  USING (is_venue_member(venue_id));

-- Venue members can insert shifts in their venue
CREATE POLICY "Venue members can insert shifts"
  ON shifts
  FOR INSERT
  WITH CHECK (is_venue_member(venue_id));

-- Venue members can update shifts in their venue
CREATE POLICY "Venue members can update shifts"
  ON shifts
  FOR UPDATE
  USING (is_venue_member(venue_id));

-- Venue members can delete shifts in their venue
CREATE POLICY "Venue members can delete shifts"
  ON shifts
  FOR DELETE
  USING (is_venue_member(venue_id));

-- Shift inventory snapshots table
-- Inventory levels captured at shift start/end
CREATE TABLE shift_inventory_snapshots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  shift_id uuid NOT NULL REFERENCES shifts(id) ON DELETE CASCADE,
  inventory_item_id uuid NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
  quantity numeric(10, 2) NOT NULL,
  snapshot_type text NOT NULL DEFAULT 'start', -- 'start', 'end', 'mid'
  notes text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(shift_id, inventory_item_id, snapshot_type)
);

-- Enable RLS on shift_inventory_snapshots
ALTER TABLE shift_inventory_snapshots ENABLE ROW LEVEL SECURITY;

-- System admins have full access
CREATE POLICY "System admins can view all snapshots"
  ON shift_inventory_snapshots
  FOR SELECT
  USING (is_system_admin());

CREATE POLICY "System admins can insert snapshots"
  ON shift_inventory_snapshots
  FOR INSERT
  WITH CHECK (is_system_admin());

CREATE POLICY "System admins can update snapshots"
  ON shift_inventory_snapshots
  FOR UPDATE
  USING (is_system_admin());

CREATE POLICY "System admins can delete snapshots"
  ON shift_inventory_snapshots
  FOR DELETE
  USING (is_system_admin());

-- Venue members can view snapshots for shifts in their venue
CREATE POLICY "Venue members can view venue snapshots"
  ON shift_inventory_snapshots
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
    )
  );

-- Venue members can insert snapshots for shifts in their venue
CREATE POLICY "Venue members can insert snapshots"
  ON shift_inventory_snapshots
  FOR INSERT
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
    )
  );

-- Venue members can update snapshots for shifts in their venue
CREATE POLICY "Venue members can update snapshots"
  ON shift_inventory_snapshots
  FOR UPDATE
  USING (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
    )
  );

-- Venue members can delete snapshots for shifts in their venue
CREATE POLICY "Venue members can delete snapshots"
  ON shift_inventory_snapshots
  FOR DELETE
  USING (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
    )
  );

-- ============================================================================
-- INDEXES FOR PERFORMANCE
-- ============================================================================

-- Venue lookups
CREATE INDEX idx_memberships_venue_id ON memberships(venue_id);
CREATE INDEX idx_memberships_user_id ON memberships(user_id);
CREATE INDEX idx_employees_venue_id ON employees(venue_id);
CREATE INDEX idx_inventory_items_venue_id ON inventory_items(venue_id);
CREATE INDEX idx_shifts_venue_id ON shifts(venue_id);
CREATE INDEX idx_shifts_employee_id ON shifts(employee_id);
CREATE INDEX idx_shifts_start_time ON shifts(start_time);
CREATE INDEX idx_shift_inventory_snapshots_shift_id ON shift_inventory_snapshots(shift_id);
CREATE INDEX idx_shift_inventory_snapshots_inventory_item_id ON shift_inventory_snapshots(inventory_item_id);

-- ============================================================================
-- TRIGGERS FOR UPDATED_AT TIMESTAMPS
-- ============================================================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- Apply triggers to all tables with updated_at
CREATE TRIGGER update_system_admins_updated_at
  BEFORE UPDATE ON system_admins
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_venues_updated_at
  BEFORE UPDATE ON venues
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_memberships_updated_at
  BEFORE UPDATE ON memberships
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_employees_updated_at
  BEFORE UPDATE ON employees
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_inventory_items_updated_at
  BEFORE UPDATE ON inventory_items
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_shifts_updated_at
  BEFORE UPDATE ON shifts
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();
