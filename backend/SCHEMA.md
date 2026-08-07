# Baristrator Database Schema Documentation

## Overview

This database schema implements a **multi-tenant SaaS architecture** for café/bar inventory and shift management. All tenant data is isolated by `venue_id`, ensuring complete data separation between different café/bar locations.

## Architecture Principles

1. **Multi-tenant isolation**: All tenant tables include `venue_id` and RLS policies enforce strict data isolation
2. **Row Level Security (RLS)**: Enabled on all tables with policies enforcing tenant boundaries
3. **UUID primary keys**: All tables use UUIDs for better distributed system compatibility
4. **Cascade deletes**: Foreign keys use `ON DELETE CASCADE` to maintain referential integrity
5. **Audit trails**: All tables include `created_at` and `updated_at` timestamps
6. **Soft deletes**: Use `active` boolean flags where appropriate instead of hard deletes

## Access Control Model

### User Roles

1. **System Admins**: Full access to all data across all venues
2. **Venue Members**: Access only to data belonging to their associated venues

### Helper Functions

- `is_system_admin()`: Checks if current authenticated user is a system administrator
- `is_venue_member(venue_id)`: Checks if current authenticated user is an active member of a specific venue

## Table Descriptions

### System Tables

#### `system_admins`
**Purpose**: Stores system-wide administrators who have access to all venues and data.

**Key Fields**:
- `user_id`: References `auth.users(id)` - links to Supabase Auth user
- `email`: Administrator email address
- `full_name`: Display name

**Access**: Only system admins can view/modify this table.

---

### Tenant Tables

#### `venues`
**Purpose**: Represents individual café/bar locations. Each venue is a separate tenant in the multi-tenant system.

**Key Fields**:
- `name`: Business name (e.g., "The Coffee House Downtown")
- `address`, `city`, `country`: Location information
- `timezone`: Venue timezone for proper shift scheduling
- `active`: Soft delete flag

**Multi-tenant**: This is the root tenant entity. All other tenant tables reference `venue_id`.

**Access**:
- System admins: Full CRUD access to all venues
- Venue members: Read/update access to their own venue only

---

#### `memberships`
**Purpose**: Links users to venues (many-to-many relationship). Defines which users belong to which venues and their roles.

**Key Fields**:
- `user_id`: References `auth.users(id)` - the authenticated user
- `venue_id`: References `venues(id)` - the venue they belong to
- `role`: User role within the venue (`owner`, `manager`, `member`)
- `active`: Whether the membership is currently active
- `invited_by`: User who created this membership

**Unique Constraint**: `(user_id, venue_id)` ensures a user can only have one membership per venue.

**Access**:
- System admins: Full CRUD access
- Users: Can view their own memberships
- Venue members: Can view all memberships for their venue

---

#### `employees`
**Purpose**: Staff members working at venues. Employees may or may not have user accounts (some may be manual entries).

**Key Fields**:
- `venue_id`: Which venue the employee works at
- `user_id`: Optional link to `auth.users(id)` if employee has an account
- `employee_number`: Unique identifier within the venue
- `first_name`, `last_name`: Employee name
- `position`: Job title (`barista`, `bartender`, `manager`, etc.)
- `hire_date`: When employee was hired
- `active`: Whether employee is currently active

**Unique Constraint**: `(venue_id, employee_number)` ensures unique employee numbers per venue.

**Access**:
- System admins: Full CRUD access
- Venue members: Full CRUD access to employees in their venue

---

#### `inventory_items`
**Purpose**: Products, ingredients, and supplies tracked at each venue. Supports inventory management with quantity tracking and reorder thresholds.

**Key Fields**:
- `venue_id`: Which venue owns this inventory item
- `name`: Item name (e.g., "Arabica Coffee Beans")
- `category`: Item category (`coffee`, `syrups`, `milk`, `alcohol`, `food`, `equipment`, `supplies`)
- `unit`: Measurement unit (`kg`, `L`, `unit`, `bottle`, etc.)
- `current_quantity`: Current stock level
- `min_quantity`: Reorder threshold - alert when stock falls below this
- `max_quantity`: Maximum storage capacity (optional)
- `cost_per_unit`: Purchase cost for accounting
- `supplier`: Vendor information
- `barcode`: Product barcode for scanning
- `active`: Whether item is still being tracked

**Access**:
- System admins: Full CRUD access
- Venue members: Full CRUD access to inventory items in their venue

---

#### `shifts`
**Purpose**: Work shifts scheduled and tracked at venues. Links employees to time periods and tracks shift status.

**Key Fields**:
- `venue_id`: Which venue the shift belongs to
- `employee_id`: Which employee is working this shift
- `start_time`: Shift start timestamp (timezone-aware)
- `end_time`: Shift end timestamp (nullable for in-progress shifts)
- `break_duration_minutes`: Total break time during shift
- `status`: Shift status (`scheduled`, `in_progress`, `completed`, `cancelled`)
- `notes`: Additional shift notes

**Constraints**: `end_time` must be after `start_time` if provided.

**Access**:
- System admins: Full CRUD access
- Venue members: Full CRUD access to shifts in their venue

---

#### `shift_inventory_snapshots`
**Purpose**: Captures inventory levels at specific points during shifts (start, mid-shift, end). Enables tracking of inventory usage per shift and helps identify discrepancies.

**Key Fields**:
- `shift_id`: Which shift this snapshot belongs to
- `inventory_item_id`: Which inventory item was measured
- `quantity`: Quantity at time of snapshot
- `snapshot_type`: When snapshot was taken (`start`, `end`, `mid`)
- `notes`: Additional notes about the snapshot

**Unique Constraint**: `(shift_id, inventory_item_id, snapshot_type)` ensures one snapshot per type per item per shift.

**Access**:
- System admins: Full CRUD access
- Venue members: Full CRUD access to snapshots for shifts in their venue

**Use Cases**:
- Track inventory consumption during shifts
- Identify discrepancies between expected and actual usage
- Generate reports on inventory movement
- Audit trail for inventory changes

---

### Account deletion functions

Three functions implement self-service account deletion (the
`delete-own-account` Edge Function that calls them is documented in
`backend/EDGE_FUNCTIONS.md`).

#### `account_deletion_classify(p_user_id uuid)`
**Purpose**: Single source of truth for the account-deletion rules. For every
venue the given user actively belongs to, returns whether they are that
venue's last active manager and which open shift, if any, blocks the
deletion — `active_shift_own` when the venue survives and the caller's own
shift is open; `active_shift_venue`, naming the shift holder, when the caller
is the last manager and *any* shift at the venue is open, because deleting
the venue would take that shift with it.

**Access**: Granted to no client role, not even `service_role`. It is called
only from inside the `SECURITY DEFINER` functions below, which execute it as
their owner. Both the preview and the binding delete call this exact
function, so the two sets of rules cannot drift apart.

#### `account_deletion_preview()` / `account_deletion_preview_for(p_user_id)`
**Purpose**: Read-only, advisory summary of what deleting an account would
do — `{ mode: "self" | "venue_cascade", blockers: [...], venues: [...] }`.
Drives the client's confirmation sheet.
- `account_deletion_preview()` — takes the id from `auth.uid()`; granted to
  `authenticated`.
- `account_deletion_preview_for(p_user_id)` — takes an explicit id, for the
  Edge Function, which runs as `service_role` and has no `auth.uid()`;
  granted to `service_role` only.

Both are advisory only. The binding checks run again inside
`delete_own_account_data()`'s own transaction.

#### `delete_own_account_data(p_user_id uuid)`
**Purpose**: Performs the actual deletion, in a single transaction.
`service_role` only, explicitly revoked from `authenticated` and unreachable
through PostgREST — it bypasses RLS and can destroy an entire venue.

**What it does**:
1. Takes `FOR UPDATE` locks on the `venues` and `memberships` rows of every
   venue the user actively belongs to, *before* classifying. This closes a
   race where either a shift opened concurrently at a venue about to be
   cascaded, or a co-manager demoted/deactivated concurrently, would
   otherwise be invisible to the classification that follows.
2. Re-runs `account_deletion_classify()` inside this transaction and raises
   (`active_shift_own` / `active_shift_venue`, as a Postgres `P0001` with the
   shift holder in `DETAIL`) if anything blocks. Nothing has been written yet
   at this point.
3. If the caller is the last manager of one or more venues: collects the
   `auth.users` ids to remove — every *active* member of those venues other
   than the caller, excluding anyone who also holds a membership (active or
   not) at a venue that survives — then deletes the venues outright. All
   venue-scoped foreign keys are `ON DELETE CASCADE`, so this one `DELETE`
   removes every tenant row belonging to them: memberships, employees,
   inventory, shifts, and everything hanging off those shifts.
4. For every id being deleted — the caller, plus anyone swept up by a venue
   cascade:
   - deletes their `inventory_logs` rows (hard-deleted, not anonymised;
     these rows are purged after 7 days regardless, so nothing durable is
     lost),
   - scrubs their `employees` row in place rather than deleting it
     (`first_name` → `'Nepoznato'`, `last_name` → `''`, `email`/`phone`/
     `user_id` → `NULL`, `employee_number` left alone) — deleting the row
     would cascade through `shifts` and every financial table hanging off
     completed shifts, destroying exactly the venue history this function
     exists to preserve,
   - nulls `shifts.opened_by_user_id`/`opened_by_name` and
     `shifts.close_shift_allowed_user_id`/`close_shift_allowed_user_name`
     wherever they appear, and `memberships.invited_by` — these three
     columns reference `auth.users` with no `ON DELETE` clause and would
     otherwise block the caller's own admin-API deletion afterward.
5. Deletes the caller's own membership at any venue they are merely leaving
   (i.e. not cascading).
6. Returns `{ mode, deleted_venue_ids, auth_user_ids_to_delete, self_user_id }`.
   The Edge Function deletes these `auth.users` rows afterwards — that
   cannot happen inside this transaction, since the Auth admin API is a
   separate service.

The id/name nulling in step 4 covers every swept member, not just the
caller: a membership removed elsewhere in the codebase does not clear what
it leaves behind, so a swept member without a surviving membership can still
own rows here. Leaving their ids set would make the Edge Function's later
admin-API delete fail on a foreign-key violation — after their membership
has already been destroyed, stranding the account for good.

---

## Relationships

```
system_admins
  └─ user_id → auth.users(id)

venues (root tenant entity)
  ├─ id ← memberships.venue_id
  ├─ id ← employees.venue_id
  ├─ id ← inventory_items.venue_id
  └─ id ← shifts.venue_id

memberships
  ├─ user_id → auth.users(id)
  └─ venue_id → venues(id)

employees
  ├─ venue_id → venues(id)
  └─ user_id → auth.users(id) [optional]

inventory_items
  └─ venue_id → venues(id)

shifts
  ├─ venue_id → venues(id)
  ├─ employee_id → employees(id)
  └─ id ← shift_inventory_snapshots.shift_id

shift_inventory_snapshots
  ├─ shift_id → shifts(id)
  └─ inventory_item_id → inventory_items(id)
```

## Row Level Security (RLS) Policies

### Policy Pattern

Three `SECURITY DEFINER` helpers drive every policy. Each resolves the calling
user via `auth.uid()`, so they are safe to call from inside a policy and are
not themselves subject to RLS:

| Helper | True when |
|---|---|
| `is_system_admin()` | the caller has a `system_admins` row |
| `is_venue_member(venue_id)` | the caller has an **active** membership in that venue (any role) |
| `is_venue_manager(venue_id)` | the caller has an **active** membership with `role = 'manager'` |

Access is **read-by-membership, write-by-role** — reads and routine stock
operations are open to any active member, while destructive or
money/price-bearing writes require a manager:

1. **System admins** — full CRUD on everything, for support and debugging.

2. **Any active venue member** (employees included)
   - `SELECT` on their venue's rows
   - `INSERT` sales, cost entries (while the shift is `in_progress`), audit
     log rows, and inventory items
   - `UPDATE` of `inventory_items.current_quantity` and `display_order` only —
     a `BEFORE UPDATE` trigger rejects edits to name, price, type, location or
     any other detail column from non-managers
   - open a shift, and close one they opened or were designated to close

3. **Venue managers only**
   - `DELETE` inventory items, shifts, and snapshots
   - `UPDATE` item details and prices, serving options, venue metadata
   - `INSERT`/`UPDATE`/`DELETE` stock warning thresholds
   - insert employee memberships for their own venue
   - all money corrections on completed shifts, via `SECURITY DEFINER` RPCs

### Security Guarantees

- **No cross-venue access.** Every tenant table is scoped by `venue_id` (or by
  a join to one, for `shift_inventory_snapshots` and
  `inventory_serving_options`). Verified by the pgTAP suite, not just asserted.
- **Financial totals are server-derived.** `end_shift_at_server_time` computes
  `cost` and `expected_money` from `shift_costs` / `shift_sales` and ignores
  any client-supplied values. A `BEFORE INSERT` trigger rejects a sale whose
  price matches neither the item's price nor one of its serving options.
- **Money is exact.** All money columns are `numeric`, never floating point.
- **One open shift per venue**, enforced by a partial unique index.
- **Deactivated users are locked out** of every path, including audit-log
  writes (`is_venue_member` requires `active = true`).

### Regression tests

These guarantees are asserted in `supabase/tests/rls_tenant_isolation_test.sql`
(19 pgTAP assertions). Run them with:

```bash
supabase test db
```

The suite covers anonymous access, cross-venue reads and writes, employee vs
manager separation inside a venue, the money-RPC authorization path, and the
structural constraints. Historically the original cross-tenant hole was a
`memberships` INSERT policy whose venue check had been removed and "delegated
to the Flutter client" — test 10 in that file exists specifically to prevent a
recurrence. **Client-side checks are never the security boundary; RLS is.**

## Indexes

Performance indexes are created on:
- Foreign key columns (`venue_id`, `user_id`, `employee_id`, etc.)
- Frequently queried columns (`start_time` on shifts)
- Composite lookups (`venue_id` + other columns)

## Triggers

### Automatic Timestamp Updates

All tables with `updated_at` columns have triggers that automatically update the timestamp on row updates:

```sql
CREATE TRIGGER update_{table}_updated_at
  BEFORE UPDATE ON {table}
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();
```

## Multi-Tenant Isolation

### How It Works

1. **Venue ID in Every Tenant Table**: All tenant tables include `venue_id` as a foreign key to `venues(id)`

2. **RLS Policy Enforcement**: Reads and routine stock operations are filtered by `is_venue_member(venue_id)`; destructive and price/money-bearing writes additionally require `is_venue_manager(venue_id)` (see the policy table above)

3. **No Cross-Tenant Queries**: Even if a user tries to query across venues, RLS policies prevent returning data from venues they don't belong to

4. **Cascade Deletes**: When a venue is deleted, all related data (employees, inventory, shifts, etc.) is automatically deleted via `ON DELETE CASCADE`

### Example Query Flow

When a venue member queries `inventory_items`:

```sql
SELECT * FROM inventory_items;
```

PostgreSQL automatically applies the RLS policy:

```sql
SELECT * FROM inventory_items
WHERE is_venue_member(venue_id) = true;
```

This ensures only inventory items from venues the user belongs to are returned.

## Best Practices

1. **Always filter by venue_id**: Even though RLS handles it, explicitly filtering by `venue_id` in application code improves query performance

2. **Use transactions**: When creating related records (e.g., shift + snapshots), wrap in a transaction

3. **Check membership before operations**: Use `is_venue_member()` function in application logic for early validation

4. **Respect active flags**: Check `active = true` when querying for current/active records

5. **Timezone awareness**: Always use `timestamptz` for timestamps and respect venue timezones when displaying times

## Future Considerations

Potential enhancements for production:

1. **Audit logging**: Add audit tables to track all data changes
2. **Soft delete support**: Implement soft deletes for all tables (currently only `venues` and `employees` have `active` flags)
3. **Tenant-level settings**: Add `venue_settings` table for per-venue configuration
4. **Inventory transactions**: Add `inventory_transactions` table for detailed inventory movement tracking
5. **Shift templates**: Add `shift_templates` for recurring shift patterns
6. **Reporting views**: Create materialized views for common reporting queries
7. **Full-text search**: Add GIN indexes for text search on names/descriptions
