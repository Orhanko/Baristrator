-- ============================================================================
-- Role-scope destructive/sensitive writes (manager vs employee)
-- ============================================================================
-- is_venue_member() is role-blind, and the initial-schema policies used it for
-- every operation — so at the API layer employees could delete inventory
-- items, delete shifts (cascading away sales/costs/snapshots), edit prices,
-- rewrite snapshots of completed shifts, and edit venue metadata. The UI hides
-- these actions from employees; the database now enforces it.
--
-- Employee flows that MUST keep working (verified against the app):
--   - sell / add stock / corrections: adjust_inventory_quantity_atomic RPC
--     (SECURITY INVOKER → needs member UPDATE on inventory_items)
--   - transfers (moveStock): member UPDATE + member INSERT on inventory_items
--     (creates the row in the target location if missing)
--   - open/close shift: member INSERT on shifts + gated UPDATE (20260303220000)
--   - start/end snapshots: member INSERT/UPDATE on snapshots while the shift
--     is in_progress (the end snapshot is taken before the close RPC runs)

-- ----------------------------------------------------------------------------
-- venues: metadata edits are manager-only (was: any member, no WITH CHECK)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can update their venue" ON venues;
CREATE POLICY "Venue managers can update their venue"
  ON venues FOR UPDATE
  TO authenticated
  USING ((SELECT public.is_venue_manager(venues.id)))
  WITH CHECK ((SELECT public.is_venue_manager(venues.id)));

-- ----------------------------------------------------------------------------
-- inventory_items: DELETE is manager-only; UPDATE stays member but a trigger
-- limits which columns non-managers may change (quantity/order only, so the
-- atomic RPC and transfers keep working while price/name/type edits are
-- manager-only).
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can delete inventory items" ON inventory_items;
CREATE POLICY "Venue managers can delete inventory items"
  ON inventory_items FOR DELETE
  TO authenticated
  USING ((SELECT public.is_venue_manager(inventory_items.venue_id)));

CREATE OR REPLACE FUNCTION public.enforce_inventory_item_update_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  -- Service-role / maintenance contexts (no JWT) are not restricted.
  IF auth.uid() IS NULL THEN
    RETURN NEW;
  END IF;

  -- Items never move between venues, regardless of role.
  IF NEW.venue_id IS DISTINCT FROM OLD.venue_id THEN
    RAISE EXCEPTION 'inventory_items.venue_id cannot be changed';
  END IF;

  IF public.is_system_admin() OR public.is_venue_manager(OLD.venue_id) THEN
    RETURN NEW;
  END IF;

  -- Non-managers may only change quantity and display order.
  IF NEW.name IS DISTINCT FROM OLD.name
    OR NEW.category IS DISTINCT FROM OLD.category
    OR NEW.unit IS DISTINCT FROM OLD.unit
    OR NEW.min_quantity IS DISTINCT FROM OLD.min_quantity
    OR NEW.max_quantity IS DISTINCT FROM OLD.max_quantity
    OR NEW.cost_per_unit IS DISTINCT FROM OLD.cost_per_unit
    OR NEW.supplier IS DISTINCT FROM OLD.supplier
    OR NEW.barcode IS DISTINCT FROM OLD.barcode
    OR NEW.notes IS DISTINCT FROM OLD.notes
    OR NEW.active IS DISTINCT FROM OLD.active
    OR NEW.price IS DISTINCT FROM OLD.price
    OR NEW.inventory_type IS DISTINCT FROM OLD.inventory_type
    OR NEW.location IS DISTINCT FROM OLD.location
    OR NEW.bottle_size IS DISTINCT FROM OLD.bottle_size
  THEN
    RAISE EXCEPTION 'Only venue managers can edit item details';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_inventory_item_update_columns ON public.inventory_items;
CREATE TRIGGER enforce_inventory_item_update_columns
  BEFORE UPDATE ON public.inventory_items
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_inventory_item_update_columns();

-- ----------------------------------------------------------------------------
-- shifts: DELETE is manager-only (was: any member; cascades to sales, costs,
-- snapshots and adjustments)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can delete shifts" ON shifts;
CREATE POLICY "Venue managers can delete shifts"
  ON shifts FOR DELETE
  TO authenticated
  USING ((SELECT public.is_venue_manager(shifts.venue_id)));

-- ----------------------------------------------------------------------------
-- shift_inventory_snapshots: members may write snapshots only while the shift
-- is in progress; deleting and completed-shift corrections are manager
-- territory (update_shift_start_snapshot RPC is SECURITY DEFINER and
-- unaffected).
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can insert snapshots" ON shift_inventory_snapshots;
CREATE POLICY "Venue members can insert snapshots"
  ON shift_inventory_snapshots FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
        AND shifts.status = 'in_progress'
    )
  );

DROP POLICY IF EXISTS "Venue members can update snapshots" ON shift_inventory_snapshots;
CREATE POLICY "Venue members can update snapshots"
  ON shift_inventory_snapshots FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_member(shifts.venue_id)
        AND shifts.status = 'in_progress'
    )
  );

DROP POLICY IF EXISTS "Venue members can delete snapshots" ON shift_inventory_snapshots;
CREATE POLICY "Venue managers can delete snapshots"
  ON shift_inventory_snapshots FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM shifts
      WHERE shifts.id = shift_inventory_snapshots.shift_id
        AND is_venue_manager(shifts.venue_id)
    )
  );

-- ----------------------------------------------------------------------------
-- inventory_serving_options: prices/pours are manager-only to write
-- (employees only need SELECT, which is unchanged)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can insert serving options" ON inventory_serving_options;
CREATE POLICY "Venue managers can insert serving options"
  ON inventory_serving_options FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_manager(i.venue_id)
    )
  );

DROP POLICY IF EXISTS "Venue members can update serving options" ON inventory_serving_options;
CREATE POLICY "Venue managers can update serving options"
  ON inventory_serving_options FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_manager(i.venue_id)
    )
  );

DROP POLICY IF EXISTS "Venue members can delete serving options" ON inventory_serving_options;
CREATE POLICY "Venue managers can delete serving options"
  ON inventory_serving_options FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM inventory_items i
      WHERE i.id = inventory_serving_options.inventory_item_id
        AND is_venue_manager(i.venue_id)
    )
  );

-- ----------------------------------------------------------------------------
-- employees: the app never writes this table from employee flows; keep member
-- SELECT, make writes manager-only
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Venue members can insert employees" ON employees;
CREATE POLICY "Venue managers can insert employees"
  ON employees FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT public.is_venue_manager(employees.venue_id)));

DROP POLICY IF EXISTS "Venue members can update employees" ON employees;
CREATE POLICY "Venue managers can update employees"
  ON employees FOR UPDATE
  TO authenticated
  USING ((SELECT public.is_venue_manager(employees.venue_id)))
  WITH CHECK ((SELECT public.is_venue_manager(employees.venue_id)));

DROP POLICY IF EXISTS "Venue members can delete employees" ON employees;
CREATE POLICY "Venue managers can delete employees"
  ON employees FOR DELETE
  TO authenticated
  USING ((SELECT public.is_venue_manager(employees.venue_id)));

-- ----------------------------------------------------------------------------
-- Atomic RPC hardening: both lacked SET search_path and were executable by
-- PUBLIC (including anon). They stay SECURITY INVOKER, so RLS still gates the
-- underlying UPDATEs.
-- ----------------------------------------------------------------------------
-- (single DO block: the CLI statement splitter mishandles multi-statement
-- ALTER FUNCTION ... SET sequences)
DO $$
BEGIN
  EXECUTE 'ALTER FUNCTION public.adjust_inventory_quantity_atomic(uuid, numeric, numeric) SET search_path = public';
  EXECUTE 'REVOKE ALL ON FUNCTION public.adjust_inventory_quantity_atomic(uuid, numeric, numeric) FROM PUBLIC, anon';
  EXECUTE 'GRANT EXECUTE ON FUNCTION public.adjust_inventory_quantity_atomic(uuid, numeric, numeric) TO authenticated, service_role';
  EXECUTE 'ALTER FUNCTION public.sell_serving_atomic(uuid, numeric) SET search_path = public';
  EXECUTE 'REVOKE ALL ON FUNCTION public.sell_serving_atomic(uuid, numeric) FROM PUBLIC, anon';
  EXECUTE 'GRANT EXECUTE ON FUNCTION public.sell_serving_atomic(uuid, numeric) TO authenticated, service_role';
END $$;
