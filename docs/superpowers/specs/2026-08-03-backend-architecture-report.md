# Baristrator — Backend Architecture, Multi-Tenancy & Cost Report

**Date:** 2026-08-03
**Scope:** Full audit of `backend/` (Supabase: 16 tables, 46 migrations, 7 edge functions, 2 cron jobs) and the backend-facing layers of `app/baristrator` (services, blocs, auth, realtime, config). Supabase pricing verified against supabase.com/pricing as of August 2026.

---

## 1. Verdict (TL;DR)

**Architecture:** The overall shape is right. One shared multi-tenant Supabase project with `venues` as the tenant root, `venue_id` on nearly every table, RLS as the isolation boundary, service-role edge functions for privileged user management, and atomic RPCs for money/stock mutations. This is the standard, correct model for a SaaS like this — do **not** switch to project-per-café.

**Readiness:** **Not safe to onboard multiple cafés today.** The tenant isolation that the architecture depends on has concrete holes: any signed-up user can join any venue (privilege escalation), one table (`shift_costs` — the cash withdrawals ledger) has **no RLS at all**, manager contact details of every café are readable without logging in, and shift financial totals are computed on the client and trusted by the server. Separately, a 7-day hard-delete cron wipes all shift/sales/audit history — an 8-day-old shift is unrecoverable, which is untenable for a business/accounting tool.

**Cost:** Effectively a non-issue. **$25/month (Supabase Pro)** covers you from launch through roughly 100+ cafés. Realistic ceiling at 500 cafés is ~$100–200/month. Per-café infrastructure cost is pennies; your SaaS pricing does not need to worry about Supabase margins.

---

## 2. How the backend is structured

### 2.1 Layering

```
Flutter app (screens → bloc cubits → services → models)
        │
        ├── PostgREST (direct table reads/writes, gated by RLS)
        ├── RPCs (atomic stock adjust, shift money ops — plpgsql functions)
        ├── Realtime (4 channels: venue, logout-signal, inventory, shifts)
        └── Edge Functions ×7 (service role: create/delete users, venues, force-logout)
                │
        Postgres: 16 tables, RLS policies, 2 pg_cron retention jobs
```

- **Client → database directly** for most reads/writes; **RLS is the only security boundary** for those paths (the anon key ships in the binary by design — that's normal for Supabase, but it makes RLS correctness existential).
- **Edge functions** hold the service-role key (never shipped to client) and all seven correctly verify the caller's JWT and role before acting. Good.
- **Manager-only money operations** go through `SECURITY DEFINER` RPCs that check `is_venue_manager()` — the right pattern, correctly applied in 7 of 8 RPCs.

### 2.2 Multi-tenancy model

- Tenant root: `venues`. Users attach via `memberships (user_id, venue_id, role)`; role values in use are `manager` and `employee`, plus a global `system_admins` table for you.
- `venue_id` with `ON DELETE CASCADE` on: memberships, employees, inventory_items, shifts, inventory_logs, shift_sales, stock_warning_thresholds, adjustments, logout signals.
- Three helper predicates drive RLS: `is_system_admin()`, `is_venue_member(venue_id)`, `is_venue_manager(venue_id)`.
- Roles are **not** in the JWT (the custom access-token hook is unconfigured), so every authorization check costs a `memberships` lookup — including up to 5 sequential queries on every app cold start.

### 2.3 App-side layering

Intended: `screens → cubits → services → Supabase`. Holds for inventory/shifts/logs/venues. Breaches: `AuthCubit` queries tables and manages channels directly (no AuthService); `settings_tab.dart` (1,900+ lines) contains its own ad-hoc data layer with six direct `functions.invoke` calls; only `AuthCubit` uses constructor injection, so the other cubits aren't unit-testable without a live backend. Realtime channels are created per-cubit and — verified — properly torn down and re-subscribed on resume.

---

## 3. Security audit — blocking issues for multi-café launch

These are ordered by severity. Items 1–5 are exploitable with nothing but the public anon key (which is in the app binary) and, for some, a free self-signup (`enable_signup = true`, no email confirmation, 6-char minimum password).

### 🔴 1. Any user can join any café (cross-tenant privilege escalation)
`backend/supabase/migrations/20260218000002_fix_manager_employee_insert_policy.sql:16-22`
The `memberships` INSERT policy is `role = 'employee' AND auth.uid() IS NOT NULL` — the venue-scoping check was deliberately removed (the migration comment says security is "delegated to the Flutter client"). Any signed-up user can insert their own membership into **any** venue, after which `is_venue_member()` grants them full read/write on that café's inventory, shifts, sales, snapshots, prices, and logs.

**Fix:** restore the check that the inserting user is an active manager of `venue_id` (or move employee creation entirely into the `create-employee` edge function, which already exists and already does this correctly, then drop the client INSERT path).

### 🔴 2. All managers' personal data readable without logging in
Same file, `:27-32`: `memberships` SELECT policy `USING (role = 'manager')` — no auth check, no `TO authenticated`. With the anon key alone: every manager's user_id, venue_id, full name, email, and phone, across all tenants. This also leaks the venue IDs needed for attack #1. The policy's stated purpose (supporting other policies) is unnecessary — RLS helper functions are `SECURITY DEFINER` and bypass RLS already.

**Fix:** drop this policy outright.

### 🔴 3. `shift_costs` has no RLS at all
`20260318000000_create_shift_costs.sql` never enables RLS. The cash withdrawal/consumption ledger of **every** café is world-readable and world-writable via PostgREST with the anon key. The manager-only RPCs guarding it are decorative while direct table access is open.

**Fix:** `ALTER TABLE shift_costs ENABLE ROW LEVEL SECURITY` + venue-member SELECT policy + (writes via the existing RPCs only). Also add the missing FK on `venue_id`.

### 🔴 4. `stock_warning_thresholds` cross-tenant read/write
`20260308140000:14-27` — `USING (true) WITH CHECK (true)` for all authenticated users. Any user can read and rewrite any café's thresholds.

### 🔴 5. `update_shift_starting_money` RPC authorization bypass
`20260429150000:51` — the permission guard is skipped entirely when `opened_by_user_id IS NULL`, there is no venue-membership check, and the function is `SECURITY DEFINER`. Null openers are actively produced by the delete-employee/manager/venue edge functions. Any authenticated user from any venue can rewrite such a shift's starting cash and forge audit-log rows with an arbitrary employee name.

### 🔴 6. Shift financials are client-computed and server-trusted
`app/baristrator/lib/services/shift_service.dart:196-207` sums `shift_sales` and `shift_costs` in Dart and passes the results to `end_shift_at_server_time`, which stores them verbatim (`20260403120000`). A modified client can close a shift with arbitrary `expected_money` and `cost` — i.e., falsify the cash reconciliation this product exists to protect.

**Fix:** make the RPC compute both sums from `shift_sales`/`shift_costs` inside the function; ignore client-supplied values. Same for sale prices: `shift_sales.price` currently comes from client memory and is never validated against `inventory_items`/`inventory_serving_options`.

### 🟠 7. Employees have manager-level power at the database layer
`is_venue_member()` is role-blind, and most table policies use it for all of SELECT/INSERT/UPDATE/DELETE. Via direct API access an employee can: delete inventory items, delete shifts (cascading away sales/costs/snapshots), edit serving-option prices, rewrite snapshots (bypassing the manager-only RPC), edit venue metadata, and erase the venue's `active` flag. Everything the UI presents as manager-only is enforced only in the UI, except the RPCs.

**Fix:** add `is_venue_manager()` to UPDATE/DELETE (and price-bearing INSERT) policies on `inventory_items`, `shifts`, `shift_inventory_snapshots`, `inventory_serving_options`, `venues`.

### 🟠 8. Committed credentials
- `backend/scripts/setup-admin-user.sh:12-16`: a `sb_secret_*`-format service-role key, plus your real personal email and plaintext password, tracked in git since the initial commit. The script targets localhost, but the key format matches hosted projects — **verify against the live project and rotate if it matches; remove the file's secrets regardless** (the sibling script `create-test-users.sh` already does it right by reading from env).
- Root `README.md` also prints the admin email/password.
- The hardcoded anon key + URL in `supabase_config.dart` is acceptable (anon keys are public by design) — but note there is **no staging environment**: the compiled default is production, and iOS has no bundle-id separation between local and prod builds.

### 🟠 9. Other confirmed gaps
- `inventory_logs`: INSERT policy doesn't check `active = true` or role (deactivated users can forge audit rows); managers can DELETE audit rows; `must_change_password` is user-metadata the user can clear themselves.
- Audit trail integrity: `item_name`, `quantity`, `employee_name` in logs are fully client-controlled.
- No CHECK constraints on `memberships.role`, `shifts.status`, or sale quantities/prices (negatives accepted); money is `numeric(10,2)` in some tables but `double precision` in `shift_costs` (float rounding in cash math).
- Nothing prevents two concurrent `in_progress` shifts per venue except Dart code (`maybeSingle()` — which *crashes* if it ever happens).
- Sale recording is fire-and-forget in the app (`home_tab.dart:1144`): stock decrement is awaited and atomic, but the `shift_sales` insert is not awaited — a failed insert silently understates revenue.
- No RLS tests, no pgTAP, no CI, and `SCHEMA.md` asserts guarantees ("RLS on all tables", "no cross-venue access") the migrations contradict.

---

## 4. Data lifecycle — the 7-day deletion problem

Two pg_cron jobs (`20260412120000`, `20260413120000`) hard-delete, nightly, across **all venues**:
- `inventory_logs` older than 7 days — the entire audit trail;
- completed `shifts` older than 7 days — cascading away `shift_sales`, `shift_costs`, snapshots, and adjustments.

After 8 days a café has zero sales records, zero cash reconciliation, zero cost history. No month-end reporting, no dispute resolution, no accounting/tax record. There is no archive table and no export. For a paid product sold to businesses this is a product-breaking policy, and it isn't even needed for cost reasons — the data is tiny (see §6).

**Recommendation:** drop both purge jobs (or extend to 12+ months / make per-venue configurable), and if old rows must leave hot tables, move them to archive tables instead of deleting.

---

## 5. App Store readiness (app-side blockers)

1. **Bundle ID is `com.example.baristrator`** — Apple auto-rejects `com.example.*`. Changing it touches iOS project files, Android Gradle, both manifests' deep-link scheme, and the Supabase redirect-URL allowlist.
2. **Account deletion:** Apple requires a self-serve account-deletion path for apps with accounts; only admin/manager-initiated deletion exists.
3. **36 raw `print()` calls ship in release builds**, logging emails and user IDs to device logs (`auth_cubit.dart`, `login_screen.dart`); services already use `debugPrint` — convert the rest.
4. **Sessions on shared café tablets:** refresh tokens persist in plain SharedPreferences/NSUserDefaults (not Keychain) and never expire (no session timebox configured). Consider `flutter_secure_storage` for session persistence (supported by `supabase_flutter` via `localStorage` override) and enabling `[auth.sessions]` inactivity timeout.
5. **Multi-venue is structurally unsupported:** `maybeSingle()` on the membership lookup means a person attached to two cafés gets an exception and **cannot log in at all**. `venueId` is threaded as a constructor argument through the whole widget tree — adding a venue picker later is a routing restructure, not a dropdown. If any customer will ever own two cafés, fix the lookup (list + picker) before they exist.
6. Currency `KM` and Bosnian strings are hardcoded in ~45 call sites *and inside database RPCs* — fine for a Bosnia-only launch, a real migration if you ever expand.
7. Offline: the app is fully online-only (no connectivity detection, no queue, no cache). Acceptable for v1, but café Wi-Fi being what it is, expect support tickets; at minimum make sale recording awaited + retried (see §3.9).

---

## 6. Scaling & what you'll pay Supabase

### 6.1 Workload model

Assumptions per café: ~5–15 accounts (1–3 managers + staff), 1–3 devices actively open during a shift, 1–3 shifts/day, a few hundred sale/stock events/day. Rows are small (tens–hundreds of bytes); there is no file storage usage at all.

| Scale | Accounts (MAU) | Concurrent realtime connections | DB growth (no purge) |
|---|---|---|---|
| 5 cafés | ~50 | ~10–15 | ~MBs/year |
| 25 cafés | ~250 | ~50–75 | tens of MB/year |
| 100 cafés | ~1,000 | ~200–300 | ~100–300 MB/year |
| 500 cafés | ~5,000 | ~1,000–1,500 | ~1–2 GB/year |

### 6.2 Supabase pricing (verified Aug 2026)

- **Free ($0):** 50k MAU, 500 MB DB, 5 GB egress, 200 realtime connections, 2M realtime messages — but **pauses after 1 week of inactivity** and has no real backups. Fine for development, not for paying customers.
- **Pro ($25/mo):** 100k MAU, 8 GB DB (then $0.125/GB), 250 GB egress (then $0.09/GB), 500 realtime connections (then $10 per 1,000), 5M realtime messages (then $2.50/M), 2M edge-function invocations, 7-day backups, $10 compute credit (= one Micro instance included).
- Compute add-ons: Micro $10 → Small $15 → Medium $60 → Large $110/mo (billed hourly).
- Point-in-Time Recovery: $100/mo (7-day window). Team plan: $599/mo (SOC2 reports, 14-day backups) — you won't need it.

### 6.3 What that means in practice

- **Launch → ~100 cafés: $25/month, flat.** Every quota is comfortably inside Pro. MAU headroom is ~100×, DB headroom ~25×, egress headroom large. The included Micro compute handles this load *provided* the missing indexes are added (see below).
- **First real cost trigger: realtime connections.** Each open app = 1 connection. You cross Pro's 500 somewhere around 150–250 cafés → +$10/mo per extra 1,000 connections. Trivial.
- **Second trigger: compute.** Around a few hundred cafés you'd likely bump Micro → Small ($15) or Medium ($60) — driven less by raw load than by query efficiency (see below).
- **~500 cafés: roughly $100–200/month total** (Pro + Medium compute + connection overage + some egress). Per-café cost stays well under $0.50/month. Your infra cost is a rounding error against any plausible per-café subscription price.
- **Do not keep the 7-day purge for cost reasons** — even years of full history for 100 cafés fits in Pro's included 8 GB.
- When cafés depend on you for cash reconciliation, consider PITR ($100/mo) — that will likely be your single biggest line item, and it's optional.

### 6.4 Performance items that affect when you need bigger compute

- **Missing indexes** (all confirmed absent): composite for the main inventory screen `(venue_id, location, inventory_type, display_order)`; `employee_logout_signals(user_id)` (realtime-filtered, no index); unindexed FKs (`shifts.opened_by_user_id`, `shift_sales.inventory_item_id`, etc.); nothing supports the nightly retention scan.
- **RLS policy cost:** policies call `is_venue_member()` unwrapped, so the plpgsql function runs **per row** on every scan of inventory/shifts/sales. Wrap as `(SELECT is_venue_member(venue_id))` to let Postgres cache it per statement — this is the single cheapest large perf win.
- **JWT claims:** enabling the `custom_access_token` hook to embed role+venue in the JWT would remove the 3–5 sequential membership queries at every login/resume and simplify policies.
- **Chatty client patterns:** shift-open/close snapshots do one upsert per item (60-item bar = 60 round-trips, twice per shift); reordering fires one UPDATE per row; `ShiftCubit` refetches full status on every realtime event; `max_rows = 1000` silently truncates log queries (no pagination in app). None block launch; all raise the compute tier you'll eventually need.
- `moveStock` is five sequential calls with no transaction — a mid-sequence failure destroys stock. Should be one RPC.

---

## 7. Recommended path to launch (priority order)

**P0 — before any real café's data goes in (all are SQL migrations + small app edits):**
1. Rotate the service-role key if live; strip credentials from `setup-admin-user.sh` and `README.md`.
2. Fix the four tenant-isolation holes: memberships INSERT policy (§3.1), manager SELECT policy (§3.2), `shift_costs` RLS (§3.3), `stock_warning_thresholds` policies (§3.4).
3. Patch `update_shift_starting_money` (venue check + remove the NULL-opener bypass) (§3.5).
4. Recompute shift financials server-side in `end_shift_at_server_time`; validate sale prices server-side (§3.6).
5. Drop or extend the 7-day purges (§4).
6. Add `TO authenticated` and role scoping (`is_venue_manager`) to write policies (§3.7).

**P1 — before App Store submission:**
7. Bundle ID off `com.example.*`; strip `print()` calls; add self-serve account deletion; bump version.
8. Await + retry `recordSale` so failed sale rows aren't silent.
9. Fix `maybeSingle()` membership lookup (multi-venue crash → picker or clear error).
10. Add the missing indexes and wrap RLS predicates in `(SELECT …)`.

**P2 — soon after launch:**
11. RLS test suite (pgTAP) + CI; a staging Supabase project (second free project) with iOS build separation.
12. Session hardening for shared tablets (secure storage, inactivity timeout).
13. Consolidate the dead/duplicate model surface: unused `employees` table vs memberships, `deleted_user_notifications`, unused `sell_serving_atomic`, role CHECK constraint, `shift_costs.venue_id` FK, money-type unification (`double precision` → `numeric`).
14. Shared auth module for the 7 edge functions; pin dependency versions; update `SCHEMA.md`/`EDGE_FUNCTIONS.md` to reality.

---

## 8. Bottom line

You've built the right architecture — shared multi-tenant Postgres with RLS isolation is exactly how this product should work, and the newer parts of the codebase (manager-guarded RPCs, edge-function authorization, realtime lifecycle handling) show the correct patterns are already in the repo. The problem is that the older table policies don't live up to the model: today the fence between cafés has holes an anonymous user can walk through, the financial numbers the product exists to safeguard are client-trusted, and a cron job burns the books every 7 days. All of it is fixable with a focused set of migrations plus modest app changes — no re-architecture required — and once fixed, Supabase will cost you $25/month until you're past roughly a hundred cafés.
