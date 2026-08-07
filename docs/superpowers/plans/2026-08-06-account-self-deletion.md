# Self-Service Account Deletion Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a manager or employee permanently delete their own account from inside the app, as required by App Store Review Guideline 5.1.1(v).

**Architecture:** A Deno Edge Function (`delete-own-account`) does what only it can — verify the caller's password and call the Supabase auth admin API — and delegates all data deletion to one `SECURITY DEFINER` Postgres function that runs in a single transaction. A read-only companion function powers the confirmation sheet. The Flutter side adds a service, a bottom sheet, and an entry point on the already-shared `PersonalInfoScreen`.

**Tech Stack:** Postgres 15 / Supabase, pgTAP (`supabase test db`), Deno Edge Functions, Flutter 3 + `flutter_bloc`, `supabase_flutter ^2.5.6`.

**Spec:** `docs/superpowers/specs/2026-08-06-account-self-deletion-design.md`

**Branch:** `feat/account-self-deletion` (already created; the spec commit is on it).

## Global Constraints

- All user-facing strings are **Bosnian**. Never ship English text to the UI.
- Migration filenames follow `YYYYMMDDHHMMSS_snake_case.sql` in `backend/supabase/migrations/`.
- Every new Postgres function uses `SECURITY DEFINER` with `SET search_path = public, pg_temp`.
- The only `memberships.role` values this feature handles are `'manager'` and `'employee'`. `'owner'` and `'member'` are legacy values kept so old rows stay valid — treat any role that is not `'manager'` as a non-manager.
- A membership counts only when `active = true`.
- `shifts.status = 'in_progress'` is the only status that blocks deletion.
- The Edge Function must never read a user id from the request body. The caller's id comes from the verified JWT only.
- pgTAP tests run inside `BEGIN; … ROLLBACK;`, declare their count with `SELECT plan(N);`, switch users with `SET LOCAL ROLE authenticated;` + `SET LOCAL request.jwt.claims = '…';`, and return with `RESET ROLE;` — match `backend/supabase/tests/rls_tenant_isolation_test.sql`.
- Flutter tests live under `app/baristrator/test/` mirroring the `lib/` path.
- Run all Flutter commands from `app/baristrator/`.

## Schema facts you will rely on (all verified against the migrations)

- All 11 venue-scoped foreign keys are `ON DELETE CASCADE`, so `DELETE FROM venues WHERE id = …` removes every tenant row. Do not hand-write a cascade.
- `inventory_logs` has `created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL` and a denormalized `employee_name text`. It is the only table storing a personal name.
- `shift_costs` has **no** user column — cost entries belong to a shift, not a person. Nothing to delete there.
- `shifts.opened_by_user_id` and `shifts.close_shift_allowed_user_id` both reference `auth.users(id)` with **no** `ON DELETE` clause, so both must be nulled before the auth user can be deleted.
- `memberships.invited_by` likewise must be nulled.
- `shifts.employee_id` is nullable (`20260220000000_shift_management_feature.sql`), so test fixtures may omit it.
- `employee_logout_signals.user_id` cascades from `auth.users`; its `venue_id` cascades from `venues`.
- A partial unique index `shifts_one_in_progress_per_venue` allows at most one `in_progress` shift per venue.
- The `employees` table exists in the schema but the app never reads or writes it. Ignore it.

## File Structure

| File | Responsibility |
|---|---|
| `backend/supabase/migrations/20260806120000_account_deletion_preview.sql` *(new)* | The shared classification helper, plus the two read-only preview entry points |
| `backend/supabase/migrations/20260806120100_delete_own_account_data.sql` *(new)* | Transactional delete, service-role only |
| `backend/supabase/tests/account_self_deletion_test.sql` *(new)* | pgTAP suite for both migrations |
| `backend/supabase/functions/delete-own-account/index.ts` *(new)* | Password re-verification, orchestration, auth user deletion |
| `app/baristrator/lib/services/account_service.dart` *(new)* | Dart wrapper for the RPC and the function, plus error-code → Bosnian mapping |
| `app/baristrator/lib/widgets/delete_account_sheet.dart` *(new)* | Confirmation sheet: consequences, password field, destructive confirm |
| `app/baristrator/lib/bloc/auth/auth_cubit.dart` *(modify)* | `completeSelfDeletion()` — tears down realtime channels, signs out locally |
| `app/baristrator/lib/screens/personal_info_screen.dart` *(modify)* | Danger-zone entry point and post-deletion navigation |
| `app/baristrator/test/services/account_service_test.dart` *(new)* | Error-code mapping |
| `app/baristrator/test/widgets/delete_account_sheet_test.dart` *(new)* | Sheet rendering and blocker behaviour |
| `backend/EDGE_FUNCTIONS.md`, `backend/SCHEMA.md`, `docs/POLITIKA-PRIVATNOSTI.md` *(modify)* | Documentation |

`settings_tab.dart` is deliberately untouched — it is already 3,272 lines, and `PersonalInfoScreen` is reached from both it (`settings_tab.dart:162`) and `employee_settings_tab.dart:111`, so one entry point serves both roles.

---

### Task 1: Classification helper and preview functions

Three functions ship together. `account_deletion_classify(uuid)` is the single source of truth for two questions — *is this user the last manager of this venue* and *is a shift open that blocks them* — and Task 2's delete function calls the same helper inside its transaction. Nothing else may re-derive those rules: if the preview and the enforcement ever disagree, the sheet tells a user they are clear to delete while the transaction refuses, or the reverse.

`account_deletion_preview_for(uuid)` shapes the helper's rows into JSON for the Edge Function (which runs as `service_role` and has no `auth.uid()`); `account_deletion_preview()` is the client-facing wrapper supplying `auth.uid()`.

**Files:**
- Create: `backend/supabase/migrations/20260806120000_account_deletion_preview.sql`
- Create: `backend/supabase/tests/account_self_deletion_test.sql`

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `public.account_deletion_classify(p_user_id uuid) RETURNS TABLE (venue_id uuid, venue_name text, is_last_manager boolean, employee_count integer, blocker_code text, blocker_holder text)` — one row per active membership. `blocker_code` is `NULL` when nothing blocks, `'active_shift_venue'` when the user is the venue's last manager and any shift is open, `'active_shift_own'` when the venue survives and the user's own shift is open. `blocker_holder` is set only alongside `'active_shift_venue'`. `employee_count` is 0 unless `is_last_manager`. Not granted to any client role.
  - `public.account_deletion_preview_for(p_user_id uuid) RETURNS jsonb` — `service_role` only.
  - `public.account_deletion_preview() RETURNS jsonb` — `authenticated` only; delegates to the above with `auth.uid()`.
  - Return shape:
    ```json
    { "mode": "self" | "venue_cascade",
      "blockers": [{ "code": "active_shift_own" | "active_shift_venue",
                     "venue_name": "…", "shift_holder": "…" }],
      "venues":   [{ "id": "uuid", "name": "…", "employee_count": 4 }] }
    ```
  - `mode` is `venue_cascade` when the caller is the last active manager of at least one venue. `venues` lists only venues that would be destroyed. `shift_holder` appears only on `active_shift_venue`.

- [ ] **Step 1: Write the failing test**

Create `backend/supabase/tests/account_self_deletion_test.sql`:

```sql
-- ============================================================================
-- Self-service account deletion: preview and transactional delete
-- ============================================================================
-- Run with:  supabase test db
--
-- Everything runs inside a transaction and is rolled back.

BEGIN;
SELECT plan(4);

-- ---------------------------------------------------------------------------
-- Fixtures
--   Venue A: two managers (mgr-a1, mgr-a2) + one employee (emp-a)
--   Venue B: one sole manager (mgr-b) + one employee (emp-b)
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('11111111-1111-1111-1111-111111111111', 'mgr-a1@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('12121212-1212-1212-1212-121212121212', 'mgr-a2@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('22222222-2222-2222-2222-222222222222', 'emp-a@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('33333333-3333-3333-3333-333333333333', 'mgr-b@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('44444444-4444-4444-4444-444444444444', 'emp-b@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Venue A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Venue B');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A1', 'mgr-a1@test.local'),
  ('12121212-1212-1212-1212-121212121212', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'manager', true, 'Manager A2', 'mgr-a2@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee A', 'emp-a@test.local'),
  ('33333333-3333-3333-3333-333333333333', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'manager', true, 'Manager B', 'mgr-b@test.local'),
  ('44444444-4444-4444-4444-444444444444', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'employee', true, 'Employee B', 'emp-b@test.local');

-- ---------------------------------------------------------------------------
-- 1-2. A manager with a co-manager deletes only themselves
-- ---------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims =
  '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}';

SELECT is(
  (public.account_deletion_preview() ->> 'mode'),
  'self',
  'manager with a co-manager deletes only themselves'
);

SELECT is(
  jsonb_array_length(public.account_deletion_preview() -> 'blockers'),
  0,
  'no blockers when no shift is open'
);

-- ---------------------------------------------------------------------------
-- 3-4. The sole manager of a venue cascades that venue
-- ---------------------------------------------------------------------------
SET LOCAL request.jwt.claims =
  '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}';

SELECT is(
  (public.account_deletion_preview() ->> 'mode'),
  'venue_cascade',
  'sole manager triggers a venue cascade'
);

SELECT is(
  (public.account_deletion_preview() -> 'venues' -> 0 ->> 'employee_count'),
  '1',
  'cascade preview counts the venue employees'
);

RESET ROLE;

SELECT * FROM finish();
ROLLBACK;
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd backend && supabase test db
```

Expected: FAIL with `function public.account_deletion_preview() does not exist`.

- [ ] **Step 3: Write the migration**

Create `backend/supabase/migrations/20260806120000_account_deletion_preview.sql`:

```sql
-- ============================================================================
-- Self-service account deletion, part 1: classification and read-only preview
-- ============================================================================
-- account_deletion_classify() answers the only two questions this feature
-- turns on — is this user the last manager of this venue, and is a shift open
-- that blocks them — once, for every caller. delete_own_account_data() (part 2)
-- calls the very same helper inside its transaction. Nothing may re-derive
-- these rules: a preview that disagrees with the enforcement either promises a
-- deletion that then refuses, or refuses one that would have succeeded.
--
-- The two preview entry points differ only in where the user id comes from:
--   * account_deletion_preview_for(uuid) — for the delete-own-account Edge
--     Function, which runs as service_role and therefore has no auth.uid().
--   * account_deletion_preview()         — for clients, supplying auth.uid().
--
-- Both previews are advisory. The binding checks are the ones part 2 runs
-- inside the deleting transaction.

CREATE OR REPLACE FUNCTION public.account_deletion_classify(p_user_id uuid)
RETURNS TABLE (
  venue_id uuid,
  venue_name text,
  is_last_manager boolean,
  employee_count integer,
  blocker_code text,
  blocker_holder text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT
    m.venue_id,
    v.name,
    lm.is_last,
    CASE WHEN lm.is_last THEN ec.cnt ELSE 0 END,
    CASE
      -- Deleting the venue takes everyone's open shift with it, so any open
      -- shift blocks the last manager, not only their own.
      WHEN lm.is_last AND vs.holder IS NOT NULL THEN 'active_shift_venue'
      -- The venue survives, so only the caller's own open shift matters.
      WHEN NOT lm.is_last AND os.own_open THEN 'active_shift_own'
      ELSE NULL
    END,
    CASE WHEN lm.is_last THEN vs.holder ELSE NULL END
  FROM public.memberships m
  JOIN public.venues v ON v.id = m.venue_id
  CROSS JOIN LATERAL (
    SELECT m.role = 'manager'
       AND (SELECT count(*)
              FROM public.memberships mm
             WHERE mm.venue_id = m.venue_id
               AND mm.role = 'manager'
               AND mm.active) = 1 AS is_last
  ) lm
  CROSS JOIN LATERAL (
    SELECT count(*)::integer AS cnt
      FROM public.memberships me
     WHERE me.venue_id = m.venue_id
       AND me.role <> 'manager'
       AND me.active
  ) ec
  -- LEFT JOIN, not CROSS: this subquery returns no row when no shift is open,
  -- and a CROSS JOIN would then drop the venue from the result entirely.
  LEFT JOIN LATERAL (
    SELECT coalesce(m2.full_name, 'Nepoznato') AS holder
      FROM public.shifts s
      LEFT JOIN public.memberships m2
        ON m2.user_id = s.opened_by_user_id
       AND m2.venue_id = s.venue_id
     WHERE s.venue_id = m.venue_id
       AND s.status = 'in_progress'
     LIMIT 1
  ) vs ON true
  CROSS JOIN LATERAL (
    SELECT EXISTS (
      SELECT 1
        FROM public.shifts s2
       WHERE s2.venue_id = m.venue_id
         AND s2.status = 'in_progress'
         AND s2.opened_by_user_id = p_user_id
    ) AS own_open
  ) os
  WHERE m.user_id = p_user_id
    AND m.active;
$$;

CREATE OR REPLACE FUNCTION public.account_deletion_preview_for(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_mode text := 'self';
  v_venues jsonb := '[]'::jsonb;
  v_blockers jsonb := '[]'::jsonb;
  r record;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'invalid_request' USING ERRCODE = 'P0001';
  END IF;

  FOR r IN SELECT * FROM public.account_deletion_classify(p_user_id) LOOP
    IF r.is_last_manager THEN
      v_mode := 'venue_cascade';
      v_venues := v_venues || jsonb_build_object(
        'id', r.venue_id,
        'name', r.venue_name,
        'employee_count', r.employee_count
      );
    END IF;

    IF r.blocker_code IS NOT NULL THEN
      -- strip_nulls keeps shift_holder off the active_shift_own blocker.
      v_blockers := v_blockers || jsonb_strip_nulls(jsonb_build_object(
        'code', r.blocker_code,
        'venue_name', r.venue_name,
        'shift_holder', r.blocker_holder
      ));
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'mode', v_mode,
    'blockers', v_blockers,
    'venues', v_venues
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.account_deletion_preview()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not_authenticated' USING ERRCODE = 'P0001';
  END IF;
  RETURN public.account_deletion_preview_for(auth.uid());
END;
$$;

-- The helper is reachable by no client role. Its callers are SECURITY DEFINER
-- and therefore execute it as the owner, so revoking it everywhere costs
-- nothing and keeps the raw classification off the public API.
REVOKE ALL ON FUNCTION public.account_deletion_classify(uuid)
  FROM public, anon, authenticated;

REVOKE ALL ON FUNCTION public.account_deletion_preview_for(uuid)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.account_deletion_preview_for(uuid) TO service_role;

REVOKE ALL ON FUNCTION public.account_deletion_preview() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.account_deletion_preview() TO authenticated;

COMMENT ON FUNCTION public.account_deletion_classify(uuid) IS
  'Single source of truth for account-deletion rules: per active membership, whether the user is the venue''s last manager and which open shift (if any) blocks deletion. Called by both the preview functions and delete_own_account_data().';

COMMENT ON FUNCTION public.account_deletion_preview() IS
  'Read-only summary of what deleting the calling user''s account would do. Drives the confirmation sheet; the binding checks are in delete_own_account_data().';

COMMENT ON FUNCTION public.account_deletion_preview_for(uuid) IS
  'service_role variant of account_deletion_preview(), for the delete-own-account Edge Function, which has no auth.uid().';
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd backend && supabase test db
```

Expected: PASS, 4/4.

- [ ] **Step 5: Commit**

```bash
git add backend/supabase/migrations/20260806120000_account_deletion_preview.sql \
        backend/supabase/tests/account_self_deletion_test.sql
git commit -m "feat(db): account deletion preview RPCs"
```

- [ ] **Step 6: Cover the blocker branches**

The four assertions above all run against fixtures with no shifts, so neither blocker branch is exercised and the `LEFT JOIN LATERAL` has no regression guard — a `CROSS JOIN` there would silently drop every venue with no open shift. Add five more assertions, raising the count to `SELECT plan(9);`:

1. An `active_shift_own` blocker surfaced through `account_deletion_preview()` for a caller whose venue survives.
2. That blocker carries no `shift_holder` key — assert key absence with `? 'shift_holder'`, not `->> 'shift_holder' IS NULL`, which would pass whether the key was stripped or merely null.
3. An `active_shift_venue` blocker whose `shift_holder` is the holder's real `full_name`, not the `'Nepoznato'` fallback.
4. A venue with no open shift still appears in the result — the guard that fails if the join is changed to `CROSS`.
5. A multi-venue caller who solely manages one venue and merely belongs to another gets `mode = 'venue_cascade'` with exactly the solely-managed venue in `venues`.

Expected after this step: PASS, 9/9 in this file.

---

### Task 2: `delete_own_account_data()` transactional RPC

The function that actually deletes. It re-runs every precondition inside its own transaction, so a shift opened between the preview and the delete aborts the whole thing rather than being destroyed underneath the person working it.

**Files:**
- Create: `backend/supabase/migrations/20260806120100_delete_own_account_data.sql`
- Modify: `backend/supabase/tests/account_self_deletion_test.sql`

**Interfaces:**
- Consumes: `public.account_deletion_classify(p_user_id uuid)` from Task 1 — the same helper the preview uses, called here inside the deleting transaction. Do not re-derive the last-manager or open-shift rules.
- Produces: `public.delete_own_account_data(p_user_id uuid) RETURNS jsonb`, executable by `service_role` only:
  ```json
  { "mode": "self" | "venue_cascade",
    "deleted_venue_ids": ["uuid", …],
    "auth_user_ids_to_delete": ["uuid", …],
    "self_user_id": "uuid" }
  ```
  `auth_user_ids_to_delete` never contains the caller; the caller comes back separately as `self_user_id` so the Edge Function can delete it last.
  Precondition failures `RAISE EXCEPTION` with `ERRCODE = 'P0001'`, the machine code as the message (`active_shift_own` / `active_shift_venue`), and for `active_shift_venue` the shift holder's name in `DETAIL`.

- [ ] **Step 1: Write the failing tests**

In `backend/supabase/tests/account_self_deletion_test.sql`, raise the `SELECT plan(N);` count by 13 — Task 1 left it at `plan(9)`, so it becomes `SELECT plan(22);` — and insert everything below immediately before `SELECT * FROM finish();` (that is, after the `RESET ROLE;` that closes Task 1's assertions).

Task 1 added its own blocker-path assertions and may have created shifts as fixtures. Before adding yours, read the file as it now stands: the numbered comments below assume assertions 1-9 precede them, and any `in_progress` shift Task 1 left open at Venue A or Venue B must be closed or deleted first, because a unique index permits only one `in_progress` shift per venue.

```sql
-- ---------------------------------------------------------------------------
-- 5-6. The delete RPC is unreachable by ordinary clients
-- ---------------------------------------------------------------------------
SELECT ok(
  NOT has_function_privilege(
    'authenticated', 'public.delete_own_account_data(uuid)', 'EXECUTE'),
  'authenticated cannot execute delete_own_account_data'
);

SELECT ok(
  has_function_privilege(
    'service_role', 'public.delete_own_account_data(uuid)', 'EXECUTE'),
  'service_role can execute delete_own_account_data'
);

-- ---------------------------------------------------------------------------
-- 7-8. An open shift blocks its opener, but nobody else
-- ---------------------------------------------------------------------------
INSERT INTO shifts(id, venue_id, start_time, status, starting_money,
                   opened_by_user_id)
VALUES ('cccccccc-cccc-cccc-cccc-cccccccccccc',
        'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        now(), 'in_progress', 100,
        '22222222-2222-2222-2222-222222222222');

SELECT throws_ok(
  $$SELECT public.delete_own_account_data(
      '22222222-2222-2222-2222-222222222222')$$,
  'P0001',
  'active_shift_own',
  'the employee holding an open shift is blocked'
);

SELECT lives_ok(
  $$SELECT public.delete_own_account_data(
      '12121212-1212-1212-1212-121212121212')$$,
  'a non-last manager is not blocked by another user''s open shift'
);

-- ---------------------------------------------------------------------------
-- 9-10. Deleting a non-last manager leaves the venue and its people alone
-- ---------------------------------------------------------------------------
SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  1,
  'deleting a non-last manager leaves the venue alive'
);

SELECT is(
  (SELECT count(*)::int FROM memberships
    WHERE venue_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' AND active),
  2,
  'only the departing manager''s membership is removed'
);

-- ---------------------------------------------------------------------------
-- 11. Completed shifts survive the departure of the person who opened them
-- ---------------------------------------------------------------------------
UPDATE shifts SET status = 'completed', end_time = now()
 WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc';

SELECT public.delete_own_account_data('22222222-2222-2222-2222-222222222222');

SELECT is(
  (SELECT count(*)::int FROM shifts
    WHERE id = 'cccccccc-cccc-cccc-cccc-cccccccccccc'
      AND opened_by_user_id IS NULL),
  1,
  'a completed shift survives with its opener cleared'
);

-- ---------------------------------------------------------------------------
-- 12-13. Any open shift blocks the sole manager, and blocks nothing else
-- ---------------------------------------------------------------------------
INSERT INTO shifts(id, venue_id, start_time, status, starting_money,
                   opened_by_user_id)
VALUES ('dddddddd-dddd-dddd-dddd-dddddddddddd',
        'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        now(), 'in_progress', 100,
        '44444444-4444-4444-4444-444444444444');

SELECT throws_ok(
  $$SELECT public.delete_own_account_data(
      '33333333-3333-3333-3333-333333333333')$$,
  'P0001',
  'active_shift_venue',
  'the sole manager is blocked by an employee''s open shift'
);

SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  1,
  'a blocked cascade leaves the venue intact'
);

-- ---------------------------------------------------------------------------
-- 14-15. With the shift closed, the sole manager cascades the venue away
-- ---------------------------------------------------------------------------
UPDATE shifts SET status = 'completed', end_time = now()
 WHERE id = 'dddddddd-dddd-dddd-dddd-dddddddddddd';

CREATE TEMP TABLE b_result AS
SELECT public.delete_own_account_data(
  '33333333-3333-3333-3333-333333333333') AS r;

SELECT is(
  (SELECT r ->> 'mode' FROM b_result),
  'venue_cascade',
  'sole manager deletion reports a venue cascade'
);

SELECT is(
  (SELECT count(*)::int FROM venues
    WHERE id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0,
  'the venue and everything cascading from it are gone'
);

-- ---------------------------------------------------------------------------
-- 16-17. A cascade returns the venue's own users, but spares shared ones
--   Venue C: sole manager mgr-c, employee emp-c (Venue C only),
--            employee emp-shared (Venue C AND surviving Venue A)
-- ---------------------------------------------------------------------------
INSERT INTO auth.users(id, email, instance_id, aud, role) VALUES
  ('55555555-5555-5555-5555-555555555555', 'mgr-c@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('66666666-6666-6666-6666-666666666666', 'emp-c@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'),
  ('77777777-7777-7777-7777-777777777777', 'emp-shared@test.local',
   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated');

INSERT INTO venues(id, name) VALUES
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'Venue C');

INSERT INTO memberships(user_id, venue_id, role, active, full_name, email) VALUES
  ('55555555-5555-5555-5555-555555555555', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
   'manager', true, 'Manager C', 'mgr-c@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
   'employee', true, 'Employee C', 'emp-c@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',
   'employee', true, 'Employee Shared', 'emp-shared@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
   'employee', true, 'Employee Shared', 'emp-shared@test.local');

CREATE TEMP TABLE c_result AS
SELECT public.delete_own_account_data(
  '55555555-5555-5555-5555-555555555555') AS r;

SELECT is(
  (SELECT count(*)::int
     FROM c_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = '66666666-6666-6666-6666-666666666666'),
  1,
  'an employee of the cascaded venue is returned for auth deletion'
);

SELECT is(
  (SELECT count(*)::int
     FROM c_result,
          jsonb_array_elements_text(r -> 'auth_user_ids_to_delete') AS t(id)
    WHERE t.id = '77777777-7777-7777-7777-777777777777'),
  0,
  'an employee who also belongs to a surviving venue keeps their account'
);
```

- [ ] **Step 2: Run the tests to verify they fail**

```bash
cd backend && supabase test db
```

Expected: FAIL with `function public.delete_own_account_data(uuid) does not exist`.

- [ ] **Step 3: Write the migration**

Create `backend/supabase/migrations/20260806120100_delete_own_account_data.sql`:

```sql
-- ============================================================================
-- Self-service account deletion, part 2: the transactional delete
-- ============================================================================
-- Everything the delete-own-account Edge Function cannot do atomically happens
-- here. The function returns the auth.users rows the caller must then remove
-- through the admin API, which cannot participate in this transaction.
--
-- Why the preconditions are re-checked here rather than only in the Edge
-- Function: checking "no shift is open" over there and deleting over here
-- leaves a time-of-check/time-of-use gap in which an employee can start a shift
-- that is then destroyed underneath them. Inside this transaction that cannot
-- happen.
--
-- SECURITY: this bypasses RLS and can destroy an entire venue, so it is
-- deliberately NOT reachable by authenticated clients through PostgREST. Only
-- service_role — that is, the Edge Function, after it has re-verified the
-- caller's password — may execute it. Because service_role has no auth.uid(),
-- the caller arrives as p_user_id, which the Edge Function derives from the
-- verified JWT and never from the request body.

CREATE OR REPLACE FUNCTION public.delete_own_account_data(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_mode text := 'self';
  v_cascade_venue_ids uuid[] := '{}';
  v_leave_venue_ids uuid[] := '{}';
  v_auth_ids uuid[] := '{}';
  r record;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION 'invalid_request' USING ERRCODE = 'P0001';
  END IF;

  -- Hold the caller's membership rows for the rest of the transaction, so a
  -- concurrent role change cannot flip the last-manager verdict between
  -- classification and the deletes below.
  PERFORM 1
  FROM public.memberships
  WHERE user_id = p_user_id
    AND active
  FOR UPDATE;

  -- Pass 1: classify every venue and refuse outright if anything blocks.
  -- account_deletion_classify() is the same helper the preview uses — the
  -- rules live in exactly one place, and this call runs inside the deleting
  -- transaction, which is what makes the verdict binding rather than advisory.
  FOR r IN SELECT * FROM public.account_deletion_classify(p_user_id) LOOP
    IF r.blocker_code IS NOT NULL THEN
      RAISE EXCEPTION '%', r.blocker_code
        USING ERRCODE = 'P0001', DETAIL = coalesce(r.blocker_holder, '');
    END IF;

    IF r.is_last_manager THEN
      v_mode := 'venue_cascade';
      v_cascade_venue_ids := v_cascade_venue_ids || r.venue_id;
    ELSE
      v_leave_venue_ids := v_leave_venue_ids || r.venue_id;
    END IF;
  END LOOP;

  -- Pass 2: act. Nothing above this line has written anything.

  IF array_length(v_cascade_venue_ids, 1) IS NOT NULL THEN
    -- Collect the auth users to remove BEFORE the venue delete cascades their
    -- memberships away. Anyone who also belongs to a surviving venue keeps
    -- their account and loses only this membership — the rule delete-venue
    -- already applies.
    SELECT coalesce(array_agg(DISTINCT m.user_id), '{}')
    INTO v_auth_ids
    FROM public.memberships m
    WHERE m.venue_id = ANY(v_cascade_venue_ids)
      AND m.user_id IS NOT NULL
      AND m.user_id <> p_user_id
      AND NOT EXISTS (
        SELECT 1
        FROM public.memberships m2
        WHERE m2.user_id = m.user_id
          AND NOT (m2.venue_id = ANY(v_cascade_venue_ids))
      );

    -- All 11 venue-scoped foreign keys are ON DELETE CASCADE, so this single
    -- statement removes every tenant row belonging to these venues.
    DELETE FROM public.venues WHERE id = ANY(v_cascade_venue_ids);
  END IF;

  -- inventory_logs is the only table holding a personal name (employee_name).
  -- Hard-delete the caller's rows everywhere; rows inside cascaded venues are
  -- already gone, so no venue filter is needed.
  DELETE FROM public.inventory_logs WHERE created_by = p_user_id;

  IF array_length(v_leave_venue_ids, 1) IS NOT NULL THEN
    DELETE FROM public.memberships
    WHERE user_id = p_user_id
      AND venue_id = ANY(v_leave_venue_ids);
  END IF;

  -- These three columns reference auth.users with no ON DELETE clause, so the
  -- auth user cannot be removed until they are cleared. Completed shifts keep
  -- their financial rows; only the attribution is dropped.
  UPDATE public.shifts SET opened_by_user_id = NULL
   WHERE opened_by_user_id = p_user_id;
  UPDATE public.shifts SET close_shift_allowed_user_id = NULL
   WHERE close_shift_allowed_user_id = p_user_id;
  UPDATE public.memberships SET invited_by = NULL
   WHERE invited_by = p_user_id;

  RETURN jsonb_build_object(
    'mode', v_mode,
    'deleted_venue_ids', to_jsonb(v_cascade_venue_ids),
    'auth_user_ids_to_delete', to_jsonb(v_auth_ids),
    'self_user_id', p_user_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account_data(uuid)
  FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.delete_own_account_data(uuid) TO service_role;

COMMENT ON FUNCTION public.delete_own_account_data(uuid) IS
  'Transactionally deletes the given user''s data, cascading the whole venue when they are its last manager. service_role only — the delete-own-account Edge Function calls it after re-verifying the caller''s password.';
```

- [ ] **Step 4: Run the tests to verify they pass**

```bash
cd backend && supabase test db
```

Expected: PASS, 22/22.

- [ ] **Step 5: Commit**

```bash
git add backend/supabase/migrations/20260806120100_delete_own_account_data.sql \
        backend/supabase/tests/account_self_deletion_test.sql
git commit -m "feat(db): transactional delete_own_account_data RPC"
```

---

### Task 3: `delete-own-account` Edge Function

The repo has no Deno toolchain, so unit-testing this function would mean adding a language runtime for one file. Instead this task ships a checked-in smoke script that exercises the real HTTP contract against the running local stack. Everything the function delegates to is already covered by Task 2's pgTAP suite; the script covers what that suite cannot reach — the password check, the refusal paths, and the status codes the Flutter client maps to Bosnian messages.

**Files:**
- Create: `backend/supabase/functions/delete-own-account/index.ts`
- Create: `backend/scripts/smoke-delete-own-account.sh`

**Interfaces:**
- Consumes: `public.account_deletion_preview_for(uuid)` (Task 1) and `public.delete_own_account_data(uuid)` (Task 2).
- Produces: `POST /functions/v1/delete-own-account`, body `{ "password": "…" }`.
  - 200 → `{ "success": true, "mode": "self" | "venue_cascade" }`
  - non-200 → `{ "error": "<english detail>", "code": "<machine code>", "detail": "<optional context>" }`
  - Codes: `invalid_password`, `active_shift_own`, `active_shift_venue`, `system_admin_forbidden`, `missing_password`, `unauthorized`, `preview_failed`, `delete_failed`.

- [ ] **Step 1: Write the function**

Create `backend/supabase/functions/delete-own-account/index.ts`:

```typescript
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
}

const delay = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  })

const fail = (code: string, error: string, status: number, detail?: string) =>
  json({ error, code, ...(detail ? { detail } : {}) }, status)

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders })
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      {
        auth: { autoRefreshToken: false, persistSession: false },
        global: {
          headers: {
            Authorization: `Bearer ${Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")}`,
          },
        },
      },
    )

    const authHeader = req.headers.get("Authorization")
    if (!authHeader) {
      return fail("unauthorized", "Missing authorization", 401)
    }

    const token = authHeader.replace("Bearer ", "")
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
    )

    const { data: { user }, error: userError } = await supabaseClient.auth
      .getUser(token)

    if (userError || !user || !user.email) {
      return fail("unauthorized", "Unauthorized", 401)
    }

    const { password } = await req.json()
    if (!password || typeof password !== "string") {
      return fail("missing_password", "Missing required field: password", 400)
    }

    // System admins are out of scope: they are not self-service creatable, and
    // removing one could orphan the platform.
    const { data: adminCheck } = await supabaseAdmin
      .from("system_admins")
      .select("id")
      .eq("user_id", user.id)
      .maybeSingle()

    if (adminCheck) {
      return fail(
        "system_admin_forbidden",
        "System administrator accounts cannot be self-deleted",
        403,
      )
    }

    // Re-verify the password. A separate client is used so the throwaway
    // session this creates never touches the caller's real session.
    const verifyClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } },
    )

    const { error: passwordError } = await verifyClient.auth
      .signInWithPassword({ email: user.email, password })

    if (passwordError) {
      return fail("invalid_password", "Password is not correct", 401)
    }

    // Advisory pre-check. It exists only so employees are not logged out for a
    // deletion that was never going to succeed; the binding checks run again
    // inside delete_own_account_data's transaction.
    const { data: preview, error: previewError } = await supabaseAdmin
      .rpc("account_deletion_preview_for", { p_user_id: user.id })

    if (previewError) {
      console.error("Preview error:", previewError)
      return fail("preview_failed", previewError.message, 400)
    }

    const blockers = (preview?.blockers ?? []) as Array<
      { code: string; venue_name?: string; shift_holder?: string }
    >
    if (blockers.length > 0) {
      const b = blockers[0]
      return fail(
        b.code,
        "Deletion is blocked by an open shift",
        409,
        b.shift_holder ?? b.venue_name,
      )
    }

    // Venue-cascade case only: warn the other venue users before their data
    // disappears. This cannot move after the delete — employee_logout_signals
    // .venue_id cascades from venues, so the insert would fail on a missing
    // foreign key — and it cannot join the transaction, because rows are
    // invisible to other clients until commit. Same ordering as delete-venue.
    const cascadeVenueIds = ((preview?.venues ?? []) as Array<{ id: string }>)
      .map((v) => v.id)

    if (cascadeVenueIds.length > 0) {
      const { data: others } = await supabaseAdmin
        .from("memberships")
        .select("user_id, venue_id")
        .in("venue_id", cascadeVenueIds)
        .neq("user_id", user.id)

      const signals = (others ?? [])
        .filter((m) => m.user_id)
        .map((m) => ({ user_id: m.user_id, venue_id: m.venue_id }))

      if (signals.length > 0) {
        await supabaseAdmin.from("employee_logout_signals").insert(signals)
        await delay(2000)
      }
    }

    const { data: result, error: deleteError } = await supabaseAdmin
      .rpc("delete_own_account_data", { p_user_id: user.id })

    if (deleteError) {
      console.error("Delete RPC error:", deleteError)
      const code = deleteError.message?.trim()
      if (code === "active_shift_own" || code === "active_shift_venue") {
        return fail(
          code,
          "Deletion is blocked by an open shift",
          409,
          deleteError.details ?? undefined,
        )
      }
      return fail("delete_failed", deleteError.message, 400)
    }

    // Auth deletion cannot join the transaction. The caller goes LAST so that a
    // failure partway through leaves them able to log in and retry rather than
    // locked out of a half-deleted account. Re-running the function is safe.
    for (const id of (result.auth_user_ids_to_delete ?? []) as string[]) {
      const { error } = await supabaseAdmin.auth.admin.deleteUser(id)
      if (error) console.error(`Auth delete failed for ${id}:`, error)
    }

    const { error: selfDeleteError } = await supabaseAdmin.auth.admin
      .deleteUser(result.self_user_id as string)

    if (selfDeleteError) {
      console.error("Self auth delete error:", selfDeleteError)
      return fail("delete_failed", selfDeleteError.message, 400)
    }

    return json({ success: true, mode: result.mode }, 200)
  } catch (error) {
    console.error("Function error:", error)
    return fail("delete_failed", (error as Error).message, 500)
  }
})
```

- [ ] **Step 2: Write the smoke script**

Create `backend/scripts/smoke-delete-own-account.sh`, modelled on the existing helper scripts in `backend/scripts/`. It must be runnable against the local stack with the function served (`supabase functions serve delete-own-account`), and it must **assert**, not merely print — exit non-zero with a clear message when a case fails, exit 0 only when every case passes.

The script seeds its own fixtures through the admin API using the local service-role key (read from `supabase status -o env` rather than hard-coded), and cleans them up on exit via a `trap` so repeated runs stay idempotent. Fixtures: one venue, one manager, one employee, each with a known password.

Cases to assert, in this order:

1. **Missing password** → 400, `code == "missing_password"`.
2. **Wrong password** → 401, `code == "invalid_password"`. This is the case with no other coverage anywhere in the project — if the password check regresses, this assertion is what catches it.
3. **Correct password while the caller holds an `in_progress` shift** → 409, `code == "active_shift_own"`.
4. **Correct password, shift closed** → 200, `success == true`, `mode == "self"`, and the caller's row is gone from `auth.users` while the venue and its other members remain.
5. **Sole manager with an employee's shift open** → 409, `code == "active_shift_venue"`, and `detail` names the employee. Verify the venue still exists afterwards.
6. **Sole manager, no shift open** → 200, `mode == "venue_cascade"`, the venue is gone, and the employee's `auth.users` row is gone too.

Print a one-line PASS/FAIL per case and a final summary. Document at the top of the file how to run it, including that the function must be served in another terminal.

- [ ] **Step 3: Run the smoke script**

```bash
cd backend && supabase functions serve delete-own-account   # terminal 1
bash backend/scripts/smoke-delete-own-account.sh            # terminal 2
```

Expected: all six cases PASS, exit 0. Paste the full output into the report — this is the only executable evidence this function has.

- [ ] **Step 4: Commit**

```bash
git add backend/supabase/functions/delete-own-account/index.ts \
        backend/scripts/smoke-delete-own-account.sh
git commit -m "feat(api): delete-own-account Edge Function with smoke script"
```

---

### Task 4: `AccountService`

**Files:**
- Create: `app/baristrator/lib/services/account_service.dart`
- Test: `app/baristrator/test/services/account_service_test.dart`

**Interfaces:**
- Consumes: the Edge Function and `account_deletion_preview()` from Tasks 1–3.
- Produces:
  - `class AccountDeletionVenue` — `const AccountDeletionVenue({required String id, required String name, required int employeeCount})`.
  - `class AccountDeletionPreview` — `const AccountDeletionPreview({required bool cascadesVenue, required List<AccountDeletionVenue> venues, required String? blockerMessage})`, plus `bool get isBlocked`.
  - `class AccountService` — `AccountService({SupabaseClient? client})`, `Future<AccountDeletionPreview> deletionPreview()`, `Future<void> deleteOwnAccount(String password)`.
  - `String accountDeletionErrorMessage(String? code, {String? detail})` — top-level, exported for direct testing.
  - `deleteOwnAccount` throws `Exception(accountDeletionErrorMessage(code, detail: detail))` on a non-200 response.

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/services/account_service_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/services/account_service.dart';

void main() {
  group('accountDeletionErrorMessage', () {
    test('maps a wrong password to Bosnian', () {
      expect(
        accountDeletionErrorMessage('invalid_password'),
        'Lozinka nije tačna.',
      );
    });

    test('maps the caller\'s own open shift', () {
      expect(
        accountDeletionErrorMessage('active_shift_own'),
        'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.',
      );
    });

    test('names the person holding the shift when the venue is blocked', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue', detail: 'Amina H.'),
        'Smjena je trenutno otvorena (Amina H.). '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('falls back gracefully when the holder is unknown', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue'),
        'Smjena je trenutno otvorena u vašem objektu. '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('treats the server placeholder name as unknown', () {
      expect(
        accountDeletionErrorMessage('active_shift_venue', detail: 'Nepoznato'),
        'Smjena je trenutno otvorena u vašem objektu. '
        'Mora biti zatvorena prije brisanja naloga.',
      );
    });

    test('never leaks an unknown code to the user', () {
      expect(
        accountDeletionErrorMessage('some_new_backend_code'),
        'Nešto nije u redu. Pokušajte ponovo.',
      );
    });

    test('handles a null code', () {
      expect(
        accountDeletionErrorMessage(null),
        'Nešto nije u redu. Pokušajte ponovo.',
      );
    });
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd app/baristrator && flutter test test/services/account_service_test.dart
```

Expected: FAIL — `Target of URI doesn't exist: 'package:baristrator/services/account_service.dart'`.

- [ ] **Step 3: Write the implementation**

Create `app/baristrator/lib/services/account_service.dart`:

```dart
import 'package:supabase_flutter/supabase_flutter.dart';

/// One venue that would be destroyed along with the account.
class AccountDeletionVenue {
  const AccountDeletionVenue({
    required this.id,
    required this.name,
    required this.employeeCount,
  });

  final String id;
  final String name;
  final int employeeCount;

  factory AccountDeletionVenue.fromJson(Map<String, dynamic> json) {
    return AccountDeletionVenue(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Ugostiteljski objekat',
      employeeCount: (json['employee_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// What deleting the current account would do, and what currently prevents it.
class AccountDeletionPreview {
  const AccountDeletionPreview({
    required this.cascadesVenue,
    required this.venues,
    required this.blockerMessage,
  });

  /// True when the user is the last manager of at least one venue, so deleting
  /// their account also destroys the venue and its employees.
  final bool cascadesVenue;

  /// The venues that would be destroyed. Empty unless [cascadesVenue].
  final List<AccountDeletionVenue> venues;

  /// A ready-to-show Bosnian reason the account cannot be deleted right now,
  /// or null when nothing blocks it.
  final String? blockerMessage;

  bool get isBlocked => blockerMessage != null;
}

/// Maps a machine code from the delete-own-account Edge Function to Bosnian.
///
/// The server speaks in codes rather than sentences so the UI stays Bosnian
/// without the backend carrying translations. Unknown codes deliberately fall
/// back instead of surfacing raw English server text.
String accountDeletionErrorMessage(String? code, {String? detail}) {
  switch (code) {
    case 'invalid_password':
      return 'Lozinka nije tačna.';
    case 'active_shift_own':
      return 'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.';
    case 'active_shift_venue':
      final holder = detail?.trim();
      if (holder != null && holder.isNotEmpty && holder != 'Nepoznato') {
        return 'Smjena je trenutno otvorena ($holder). '
            'Mora biti zatvorena prije brisanja naloga.';
      }
      return 'Smjena je trenutno otvorena u vašem objektu. '
          'Mora biti zatvorena prije brisanja naloga.';
    case 'system_admin_forbidden':
      return 'Administratorski nalozi se ne mogu obrisati iz aplikacije.';
    case 'missing_password':
      return 'Unesite lozinku.';
    case 'unauthorized':
      return 'Sesija je istekla. Prijavite se ponovo.';
    default:
      return 'Nešto nije u redu. Pokušajte ponovo.';
  }
}

class AccountService {
  AccountService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Reads what deleting the current account would do. No password required.
  Future<AccountDeletionPreview> deletionPreview() async {
    final data = await _supabase.rpc('account_deletion_preview');
    final map = Map<String, dynamic>.from(data as Map);

    final blockers = (map['blockers'] as List? ?? const [])
        .map((b) => Map<String, dynamic>.from(b as Map))
        .toList();

    return AccountDeletionPreview(
      cascadesVenue: map['mode'] == 'venue_cascade',
      venues: (map['venues'] as List? ?? const [])
          .map((v) => AccountDeletionVenue.fromJson(
              Map<String, dynamic>.from(v as Map)))
          .toList(),
      blockerMessage: blockers.isEmpty
          ? null
          : accountDeletionErrorMessage(
              blockers.first['code'] as String?,
              detail: blockers.first['shift_holder'] as String?,
            ),
    );
  }

  /// Permanently deletes the current account. On success the caller's session
  /// is dead — the caller must tear down and route to the login screen.
  ///
  /// `functions.invoke` THROWS `FunctionException` on any non-2xx response
  /// rather than returning one (verified in functions_client 2.5.0: it returns
  /// a `FunctionResponse` only for 2xx). The server's error body — and with it
  /// the machine code that selects the Bosnian message — therefore arrives on
  /// the exception's `details`, never on a returned response. Checking
  /// `response.status != 200` looks right and is dead code: every rejection
  /// would collapse into the generic fallback, and the user would be told
  /// "something went wrong" instead of "your password is not correct".
  ///
  /// Note the sibling services in this codebase (`admin_service.dart`,
  /// `manager_service.dart`) do use the status-check pattern and have this bug
  /// latent. Do not copy them here; fixing them is out of scope for this task.
  Future<void> deleteOwnAccount(String password) async {
    try {
      await _supabase.functions.invoke(
        'delete-own-account',
        body: {'password': password},
      );
    } on FunctionException catch (e) {
      // `details` holds the decoded JSON body when the response was JSON, and
      // a plain string otherwise.
      final details = e.details;
      final map = details is Map
          ? Map<String, dynamic>.from(details)
          : const <String, dynamic>{};
      throw Exception(accountDeletionErrorMessage(
        map['code'] as String?,
        detail: map['detail'] as String?,
      ));
    } catch (_) {
      // Network failure, timeout, malformed response: generic Bosnian message.
      throw Exception(accountDeletionErrorMessage(null));
    }
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd app/baristrator && flutter test test/services/account_service_test.dart
```

Expected: PASS, 7/7.

- [ ] **Step 5: Commit**

```bash
git add app/baristrator/lib/services/account_service.dart \
        app/baristrator/test/services/account_service_test.dart
git commit -m "feat(app): AccountService for self-service account deletion"
```

---

### Task 5: `DeleteAccountSheet`

The sheet is a pure widget: it takes an already-loaded preview and an injected `AccountService`, and pops `true` on success. Navigation and auth teardown belong to the caller (Task 6), which keeps this widget testable without a Supabase session.

**Files:**
- Create: `app/baristrator/lib/widgets/delete_account_sheet.dart`
- Test: `app/baristrator/test/widgets/delete_account_sheet_test.dart`

**Interfaces:**
- Consumes: `AccountDeletionPreview`, `AccountDeletionVenue`, `AccountService` (Task 4); `AppButton` / `AppButtonVariant` from `widgets/app_button.dart`; `AppTextField` from `widgets/app_text_field.dart`; `AppModalScrollBody` from `widgets/app_modal_bottom_sheet.dart`.
- Produces: `class DeleteAccountSheet extends StatefulWidget`, constructed as `DeleteAccountSheet({required AccountDeletionPreview preview, required AccountService service})`. Pops its route with `true` after a successful deletion and with nothing when cancelled.

- [ ] **Step 1: Write the failing test**

Create `app/baristrator/test/widgets/delete_account_sheet_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baristrator/services/account_service.dart';
import 'package:baristrator/widgets/delete_account_sheet.dart';

/// Stand-in for AccountService so the sheet can be driven without Supabase.
/// Only public members are part of the interface, so implementing the two
/// methods is enough.
class _FakeAccountService implements AccountService {
  _FakeAccountService({this.throwMessage});

  final String? throwMessage;
  int deleteCalls = 0;
  String? lastPassword;

  @override
  Future<void> deleteOwnAccount(String password) async {
    deleteCalls++;
    lastPassword = password;
    if (throwMessage != null) throw Exception(throwMessage);
  }

  @override
  Future<AccountDeletionPreview> deletionPreview() async =>
      throw UnimplementedError('the sheet never loads its own preview');
}

Future<void> pumpSheet(
  WidgetTester tester, {
  required AccountDeletionPreview preview,
  required AccountService service,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DeleteAccountSheet(preview: preview, service: service),
      ),
    ),
  );
}

void main() {
  const noBlockers = AccountDeletionPreview(
    cascadesVenue: false,
    venues: [],
    blockerMessage: null,
  );

  testWidgets('self deletion asks only for the password', (tester) async {
    await pumpSheet(tester, preview: noBlockers, service: _FakeAccountService());

    expect(find.text('Obriši nalog'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    // No venue warning when only the caller's own account goes.
    expect(find.textContaining('zaposlenika'), findsNothing);
  });

  testWidgets('venue cascade names the venue and its employee count',
      (tester) async {
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: true,
        venues: [
          AccountDeletionVenue(
            id: 'v1',
            name: 'Kafe Bar Sarajevo',
            employeeCount: 4,
          ),
        ],
        blockerMessage: null,
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('Kafe Bar Sarajevo'), findsOneWidget);
    expect(find.textContaining('4 zaposlenika'), findsOneWidget);
  });

  testWidgets('a blocker replaces the password field', (tester) async {
    await pumpSheet(
      tester,
      preview: const AccountDeletionPreview(
        cascadesVenue: false,
        venues: [],
        blockerMessage:
            'Imate otvorenu smjenu. Zatvorite je prije brisanja naloga.',
      ),
      service: _FakeAccountService(),
    );

    expect(find.textContaining('Imate otvorenu smjenu'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('an empty password does not call the service', (tester) async {
    final service = _FakeAccountService();
    await pumpSheet(tester, preview: noBlockers, service: service);

    await tester.tap(find.text('Obriši nalog').last);
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 0);
    expect(find.text('Unesite lozinku.'), findsOneWidget);
  });

  testWidgets('a failed deletion shows the Bosnian message inline',
      (tester) async {
    final service = _FakeAccountService(throwMessage: 'Lozinka nije tačna.');
    await pumpSheet(tester, preview: noBlockers, service: service);

    await tester.enterText(find.byType(TextField), 'wrong-password');
    await tester.tap(find.text('Obriši nalog').last);
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 1);
    expect(service.lastPassword, 'wrong-password');
    expect(find.text('Lozinka nije tačna.'), findsOneWidget);
  });
}
```

Note: `find.text('Obriši nalog')` matches both the sheet header and the confirm button, which is why the taps use `.last` and the first assertion uses `findsWidgets`.

- [ ] **Step 2: Run the test to verify it fails**

```bash
cd app/baristrator && flutter test test/widgets/delete_account_sheet_test.dart
```

Expected: FAIL — `Target of URI doesn't exist: 'package:baristrator/widgets/delete_account_sheet.dart'`.

- [ ] **Step 3: Write the widget**

Create `app/baristrator/lib/widgets/delete_account_sheet.dart`:

```dart
import 'package:flutter/material.dart';

import '../services/account_service.dart';
import 'app_button.dart';
import 'app_modal_bottom_sheet.dart';
import 'app_text_field.dart';

/// Confirmation sheet for permanently deleting the signed-in account.
///
/// A pure widget: it renders an already-loaded [preview] and reports success by
/// popping `true`. Signing out and routing to the login screen is the caller's
/// job, which keeps this testable without a Supabase session.
class DeleteAccountSheet extends StatefulWidget {
  const DeleteAccountSheet({
    super.key,
    required this.preview,
    required this.service,
  });

  final AccountDeletionPreview preview;
  final AccountService service;

  @override
  State<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<DeleteAccountSheet> {
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Unesite lozinku.');
      return;
    }

    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    try {
      await widget.service.deleteOwnAccount(password);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorMessage =
            e.toString().replaceFirst(RegExp(r'^Exception:?\s*'), '');
      });
    }
  }

  String get _consequenceText {
    if (!widget.preview.cascadesVenue) {
      return 'Vaš nalog i vaši zapisi bit će trajno obrisani. '
          'Ova radnja se ne može poništiti.';
    }

    final venue =
        widget.preview.venues.isNotEmpty ? widget.preview.venues.first : null;
    if (venue == null) {
      return 'Vi ste jedini menadžer. Brisanjem naloga trajno se briše i '
          'ugostiteljski objekat sa svim podacima. '
          'Ova radnja se ne može poništiti.';
    }

    return 'Vi ste jedini menadžer objekta "${venue.name}". '
        'Brisanjem naloga trajno se brišu objekat, svi njegovi podaci i '
        '${venue.employeeCount} zaposlenika. '
        'Ova radnja se ne može poništiti.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocker = widget.preview.blockerMessage;

    return AppModalScrollBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  color: theme.colorScheme.error, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Obriši nalog',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(_consequenceText, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 20),
          if (blocker != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                blocker,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onErrorContainer),
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              label: 'U redu',
              variant: AppButtonVariant.cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else ...[
            Text(
              'Potvrdite svojom lozinkom:',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              enabled: !_isDeleting,
              decoration: InputDecoration(
                labelText: 'Lozinka',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_off
                      : Icons.visibility),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            AppButton(
              label: 'Obriši nalog',
              variant: AppButtonVariant.destructive,
              isLoading: _isDeleting,
              onPressed: _isDeleting ? null : _confirmDelete,
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'Odustani',
              variant: AppButtonVariant.cancel,
              onPressed: _isDeleting ? null : () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Run the test to verify it passes**

```bash
cd app/baristrator && flutter test test/widgets/delete_account_sheet_test.dart
```

Expected: PASS, 5/5.

- [ ] **Step 5: Commit**

```bash
git add app/baristrator/lib/widgets/delete_account_sheet.dart \
        app/baristrator/test/widgets/delete_account_sheet_test.dart
git commit -m "feat(app): delete account confirmation sheet"
```

---

### Task 6: Entry point and post-deletion teardown

`AuthWrapper` (`baristrator_bootstrap.dart:190`) is a `BlocBuilder` that swaps the **home widget** only. Pushed routes such as `PersonalInfoScreen` sit above it in the Navigator and survive an auth state change, so the routes must be popped explicitly — otherwise the user is left staring at the settings screen of an account that no longer exists.

**Files:**
- Modify: `app/baristrator/lib/bloc/auth/auth_cubit.dart` (add a method directly after `logout()`, which ends at line 632)
- Modify: `app/baristrator/lib/screens/personal_info_screen.dart`

**Interfaces:**
- Consumes: `DeleteAccountSheet` (Task 5), `AccountService` / `AccountDeletionPreview` (Task 4), `showAppModalBottomSheet` from `widgets/app_modal_bottom_sheet.dart`.
- Produces: `Future<void> AuthCubit.completeSelfDeletion()`.

- [ ] **Step 1: Add `completeSelfDeletion()` to AuthCubit**

In `app/baristrator/lib/bloc/auth/auth_cubit.dart`, immediately after the existing `logout()` method, add:

```dart
  /// Tears down after the user deleted their own account.
  ///
  /// Deliberately not [logout]: the auth user no longer exists server-side, so
  /// a normal `signOut()` round-trip can fail and would leave the user stranded
  /// on a dead session behind a "Logout failed" error. A local sign-out is
  /// enough — there is no server session left to revoke.
  Future<void> completeSelfDeletion() async {
    await _venueChannel?.unsubscribe();
    _venueChannel = null;
    await _employeeLogoutChannel?.unsubscribe();
    _employeeLogoutChannel = null;
    try {
      await _supabase.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Already gone server-side; clearing local state is what matters.
    }
    emit(AuthUnauthenticated());
  }
```

`SignOutScope` comes from `supabase_flutter`, which this file already imports.

- [ ] **Step 2: Verify it compiles**

```bash
cd app/baristrator && flutter analyze lib/bloc/auth/auth_cubit.dart
```

Expected: no issues.

There is no unit test for this method. It only orchestrates Supabase channel teardown and a sign-out, so any test would assert nothing beyond its own mocks. It is covered by the manual verification in Step 5.

- [ ] **Step 3: Add the danger zone to PersonalInfoScreen**

In `app/baristrator/lib/screens/personal_info_screen.dart`, add these imports alongside the existing ones:

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/auth/auth_cubit.dart';
import '../services/account_service.dart';
import '../widgets/app_modal_bottom_sheet.dart';
import '../widgets/delete_account_sheet.dart';
```

Add this method to `_PersonalInfoScreenState`, next to `_updateUsername()`:

```dart
  Future<void> _openDeleteAccount() async {
    final service = AccountService();

    setState(() => _isLoading = true);
    final AccountDeletionPreview preview;
    try {
      preview = await service.deletionPreview();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userFacingError(e)),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = false);

    final deleted = await showAppModalBottomSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => DeleteAccountSheet(preview: preview, service: service),
    );

    if (deleted != true || !mounted) return;

    // AuthWrapper swaps only the home widget, so this pushed route would
    // otherwise stay on screen after the account is gone.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await context.read<AuthCubit>().completeSelfDeletion();
  }
```

Then add the danger zone as the last child of the outer `Column` in `build()` — immediately after the closing `),` of the password section and before the `],` that ends the column (around line 415):

```dart
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PersonalInfoSectionTitle(
                    icon: Icons.delete_forever_outlined,
                    iconColor: Theme.of(context).colorScheme.error,
                    backgroundColor:
                        Theme.of(context).colorScheme.error.withOpacity(0.1),
                    borderColor:
                        Theme.of(context).colorScheme.error.withOpacity(0.3),
                    title: 'Brisanje naloga',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Trajno brisanje vašeg naloga. '
                    'Ova radnja se ne može poništiti.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Obriši nalog',
                    variant: AppButtonVariant.destructive,
                    onPressed: _isLoading ? null : _openDeleteAccount,
                  ),
                ],
              ),
            ),
```

- [ ] **Step 4: Verify the app analyzes and the whole suite passes**

```bash
cd app/baristrator && flutter analyze && flutter test
```

Expected: no analyzer issues; every test passes, including the pre-existing ones.

- [ ] **Step 5: Manual verification**

Run the app against the local stack and confirm end to end:
1. Employee → Postavke → Lični podaci → Obriši nalog → the sheet states only the personal consequence; the password is accepted and the app returns to the login screen.
2. The same employee with an open shift → the sheet shows the blocker and no password field.
3. Sole manager → the sheet names the venue and its employee count; after deletion, an employee still signed in receives the existing "Račun obrisan" dialog and is logged out.

- [ ] **Step 6: Commit**

```bash
git add app/baristrator/lib/bloc/auth/auth_cubit.dart \
        app/baristrator/lib/screens/personal_info_screen.dart
git commit -m "feat(app): delete account entry point on the personal info screen"
```

---

### Task 7: Documentation

App Store review checks that the privacy policy matches in-app behaviour, so this task is release-blocking, not housekeeping.

**Files:**
- Modify: `backend/EDGE_FUNCTIONS.md`
- Modify: `backend/SCHEMA.md`
- Modify: `docs/POLITIKA-PRIVATNOSTI.md`

- [ ] **Step 1: Document the Edge Function**

Append to `backend/EDGE_FUNCTIONS.md`, matching the formatting of the entries already there:

```markdown
### `delete-own-account`

Lets the signed-in user permanently delete their own account. Required by App
Store Review Guideline 5.1.1(v).

**Request:** `POST` with `{ "password": "<current password>" }`. The caller's id
comes from the verified JWT and never from the body.

**Response:** `200 { "success": true, "mode": "self" | "venue_cascade" }`, or a
non-200 with `{ "error", "code", "detail" }` where `code` is one of
`invalid_password`, `active_shift_own`, `active_shift_venue`,
`system_admin_forbidden`, `missing_password`, `unauthorized`, `preview_failed`,
`delete_failed`.

**Behaviour:** verifies the password, refuses system administrators, then calls
`delete_own_account_data()`, which performs all data deletion in one
transaction. A manager who is the last active manager of a venue takes the venue
and its employees with them; for that case only, logout signals are sent to the
other venue users *before* the delete — they cannot be sent after, because the
signals table cascades from `venues`. Auth users are removed through the admin
API afterwards, the caller last, so a partial failure is safely retryable.

Blocked while a shift is open: the caller's own shift for a plain deletion, and
any shift at the venue when the venue itself would be destroyed.
```

- [ ] **Step 2: Document the RPCs**

Append to `backend/SCHEMA.md`, after the table descriptions:

```markdown
### Account deletion functions

- `account_deletion_preview()` — read-only, `authenticated`. Returns
  `{ mode, blockers, venues }` describing what deleting the caller's account
  would do. Drives the confirmation sheet; advisory only.
- `account_deletion_preview_for(p_user_id)` — `service_role` variant of the
  above for the Edge Function, which has no `auth.uid()`. Holds the shared body.
- `delete_own_account_data(p_user_id)` — `service_role` **only**, explicitly
  revoked from `authenticated` so it is unreachable through PostgREST.
  Re-checks every precondition inside its own transaction, deletes the caller's
  `inventory_logs` and membership, nulls `shifts.opened_by_user_id`,
  `shifts.close_shift_allowed_user_id` and `memberships.invited_by`, and deletes
  the whole venue when the caller is its last manager. Completed shifts survive
  with a null opener so venue turnover records stay intact. Returns the
  `auth.users` ids the caller must then delete through the admin API.
```

- [ ] **Step 3: Document deletion in the privacy policy**

Add a section to `docs/POLITIKA-PRIVATNOSTI.md`, in Bosnian, matching the surrounding style:

```markdown
## Brisanje naloga

Nalog možete trajno obrisati u aplikaciji: **Postavke → Lični podaci →
Obriši nalog**. Brisanje se potvrđuje unosom lozinke i ne može se poništiti.

Brisanjem naloga trajno se uklanjaju vaš korisnički nalog i zapisi o vašim
radnjama u aplikaciji. Evidencija o poslovanju ugostiteljskog objekta
(zatvorene smjene i pripadajući finansijski podaci) ostaje objektu, ali bez
podataka koji vas identifikuju.

Ako ste jedini menadžer ugostiteljskog objekta, brisanjem vašeg naloga trajno se
brišu i sam objekat, svi njegovi podaci i nalozi svih njegovih zaposlenika.

Nalog nije moguće obrisati dok je smjena otvorena. Smjenu je potrebno prvo
zatvoriti.
```

- [ ] **Step 4: Commit**

```bash
git add backend/EDGE_FUNCTIONS.md backend/SCHEMA.md docs/POLITIKA-PRIVATNOSTI.md
git commit -m "docs: account self-deletion in API, schema, and privacy policy"
```

---

## Deployment

After all tasks are merged:

```bash
cd backend
supabase db push
supabase functions deploy delete-own-account
```

Then confirm on the deployed database that the guard actually holds:

```sql
SELECT has_function_privilege('authenticated',
  'public.delete_own_account_data(uuid)', 'EXECUTE');
-- must return false
```
