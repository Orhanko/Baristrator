-- ============================================================================
-- Baristrator Seed Data
-- Test data for development and testing
-- ============================================================================

-- Note: This seed file assumes you have created auth users via Supabase Auth.
-- For local development, you can create users via Supabase Studio or Auth API.
-- Replace the UUIDs below with actual auth.users IDs from your setup.

-- ============================================================================
-- SAMPLE VENUE
-- ============================================================================
-- Enable pgcrypto extension for password hashing
CREATE EXTENSION IF NOT EXISTS pgcrypto;

INSERT INTO venues (id, name, address, city, country, active)
VALUES (
  '00000000-0000-0000-0000-000000000001',
  'The Coffee House Downtown',
  '123 Main Street',
  'San Francisco',
  'USA',
  true
);

-- ============================================================================
-- SAMPLE SYSTEM ADMIN
-- ============================================================================

-- NOTE: System admin users should be created via the Auth API, not directly in SQL.
-- Run the setup script after database reset:
--   ./scripts/setup-admin-user.sh
--
-- This ensures proper password hashing and auth schema integrity.


-- ============================================================================
-- SAMPLE MEMBERSHIP
-- ============================================================================

-- IMPORTANT: Replace '00000000-0000-0000-0000-000000000200' with an actual auth.users.id
-- This represents a user who is a member of the test venue

-- Uncomment and update after creating an auth user:
/*
INSERT INTO memberships (user_id, venue_id, role, active)
VALUES (
  '00000000-0000-0000-0000-000000000200', -- Replace with actual auth.users.id
  '00000000-0000-0000-0000-000000000001',
  'owner',
  true
);
*/

-- ============================================================================
-- SAMPLE EMPLOYEES
-- ============================================================================

INSERT INTO employees (
  id,
  venue_id,
  employee_number,
  first_name,
  last_name,
  email,
  phone,
  position,
  hire_date,
  active
)
VALUES
  (
    '00000000-0000-0000-0000-000000000010',
    '00000000-0000-0000-0000-000000000001',
    'EMP001',
    'John',
    'Smith',
    'john.smith@coffeehouse.com',
    '+1-555-0101',
    'barista',
    '2024-01-15',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000011',
    '00000000-0000-0000-0000-000000000001',
    'EMP002',
    'Sarah',
    'Johnson',
    'sarah.johnson@coffeehouse.com',
    '+1-555-0102',
    'manager',
    '2023-06-01',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000012',
    '00000000-0000-0000-0000-000000000001',
    'EMP003',
    'Mike',
    'Williams',
    'mike.williams@coffeehouse.com',
    '+1-555-0103',
    'barista',
    '2024-03-10',
    true
  );

-- ============================================================================
-- SAMPLE INVENTORY ITEMS
-- ============================================================================

INSERT INTO inventory_items (
  id,
  venue_id,
  name,
  category,
  unit,
  current_quantity,
  min_quantity,
  max_quantity,
  cost_per_unit,
  supplier,
  barcode,
  notes,
  active
)
VALUES
  (
    '00000000-0000-0000-0000-000000000020',
    '00000000-0000-0000-0000-000000000001',
    'Arabica Coffee Beans',
    'coffee',
    'kg',
    25.50,
    10.00,
    50.00,
    15.99,
    'Premium Coffee Co.',
    '1234567890123',
    'Organic, single-origin',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000021',
    '00000000-0000-0000-0000-000000000001',
    'Whole Milk',
    'milk',
    'L',
    30.00,
    15.00,
    60.00,
    2.49,
    'Local Dairy Farm',
    '2345678901234',
    'Fresh daily delivery',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000022',
    '00000000-0000-0000-0000-000000000001',
    'Vanilla Syrup',
    'syrups',
    'bottle',
    12.00,
    5.00,
    20.00,
    8.99,
    'Flavor Co.',
    '3456789012345',
    'Sugar-free option available',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000023',
    '00000000-0000-0000-0000-000000000001',
    'Espresso Cups',
    'equipment',
    'unit',
    50.00,
    20.00,
    100.00,
    3.50,
    'Restaurant Supply',
    '4567890123456',
    'Ceramic, 2oz',
    true
  ),
  (
    '00000000-0000-0000-0000-000000000024',
    '00000000-0000-0000-0000-000000000001',
    'Paper Cups (12oz)',
    'supplies',
    'unit',
    500.00,
    200.00,
    1000.00,
    0.15,
    'Eco Cups Inc.',
    '5678901234567',
    'Compostable',
    true
  );

-- ============================================================================
-- SAMPLE SHIFTS
-- ============================================================================

INSERT INTO shifts (
  id,
  venue_id,
  employee_id,
  start_time,
  end_time,
  break_duration_minutes,
  notes,
  status
)
VALUES
  (
    '00000000-0000-0000-0000-000000000030',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000010',
    '2025-02-13 06:00:00-08',
    '2025-02-13 14:00:00-08',
    30,
    'Morning shift - busy period',
    'completed'
  ),
  (
    '00000000-0000-0000-0000-000000000031',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000011',
    '2025-02-13 14:00:00-08',
    '2025-02-13 22:00:00-08',
    30,
    'Evening shift - manager on duty',
    'completed'
  ),
  (
    '00000000-0000-0000-0000-000000000032',
    '00000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000012',
    '2025-02-14 06:00:00-08',
    NULL,
    0,
    'Current shift',
    'in_progress'
  );

-- ============================================================================
-- SAMPLE SHIFT INVENTORY SNAPSHOTS
-- ============================================================================

INSERT INTO shift_inventory_snapshots (
  shift_id,
  inventory_item_id,
  quantity,
  snapshot_type,
  notes
)
VALUES
  -- Start snapshots for completed shift
  (
    '00000000-0000-0000-0000-000000000030',
    '00000000-0000-0000-0000-000000000020',
    28.00,
    'start',
    'Opening inventory check'
  ),
  (
    '00000000-0000-0000-0000-000000000030',
    '00000000-0000-0000-0000-000000000021',
    32.00,
    'start',
    'Opening inventory check'
  ),
  -- End snapshots for completed shift
  (
    '00000000-0000-0000-0000-000000000030',
    '00000000-0000-0000-0000-000000000020',
    25.50,
    'end',
    'Closing inventory check - used 2.5kg'
  ),
  (
    '00000000-0000-0000-0000-000000000030',
    '00000000-0000-0000-0000-000000000021',
    30.00,
    'end',
    'Closing inventory check - used 2L'
  ),
  -- Start snapshot for in-progress shift
  (
    '00000000-0000-0000-0000-000000000032',
    '00000000-0000-0000-0000-000000000020',
    25.50,
    'start',
    'Opening inventory check'
  ),
  (
    '00000000-0000-0000-0000-000000000032',
    '00000000-0000-0000-0000-000000000021',
    30.00,
    'start',
    'Opening inventory check'
  );

-- ============================================================================
-- NOTES FOR DEVELOPMENT
-- ============================================================================

-- To use this seed file with actual auth users:
-- 1. Start Supabase locally: supabase start
-- 2. Create users via Supabase Studio (Auth section) or Auth API
-- 3. Copy the user UUIDs from auth.users table
-- 4. Update the placeholder UUIDs in this file
-- 5. Run: supabase db reset --seed

-- Alternatively, you can insert seed data manually after creating users:
-- psql postgresql://postgres:postgres@localhost:54322/postgres -f supabase/seed.sql
