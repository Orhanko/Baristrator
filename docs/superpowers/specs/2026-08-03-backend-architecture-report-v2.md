# Baristrator — Backend Architecture, Multi-Tenancy & Cost Report (v2, post-remediation)

**Date:** 2026-08-03
**Supersedes:** `2026-08-03-backend-architecture-report.md` (the initial audit). This version reflects the state **after** the 7 blocking security fixes were written, verified, committed (`027e892`), and applied to the production project `jsqbsfadzdkjtngndlsd` via `supabase db push`.
**Scope:** Supabase backend (16 tables, now 52 migrations, 7 edge functions, 2 cron jobs) and the backend-facing layers of `app/baristrator`. Supabase pricing verified against supabase.com/pricing, August 2026.

---

## 1. Verdict (TL;DR)

**Architecture:** Correct and unchanged. One shared multi-tenant Supabase project, `venues` as tenant root, `venue_id` on nearly every table, RLS as the isolation boundary, service-role edge functions for privileged user management, atomic + manager-guarded RPCs for money/stock mutations. This is the right model — do not switch to project-per-café.

**Readiness — changed since v1.** The seven holes that made it unsafe to onboard multiple cafés are now **closed and live in production**: tenant isolation is enforced at the database, not just the UI; the `shift_costs` cash ledger has RLS; manager contact details are no longer world-readable; shift financials are computed and trusted server-side. What remains before a public launch is now **operational and app-store work**, not tenant-isolation security: the 7-day data purge, committed credentials in a script, the `com.example.*` bundle ID, and the single-venue-per-user login assumption.

**Cost:** Unchanged and still a non-issue. **$25/month (Supabase Pro)** covers launch through ~100 cafés; ~$100–200/month at 500 cafés. Per-café infra cost is pennies.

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

- The client talks to Postgres directly for most reads/writes; **RLS is the security boundary** for those paths (the anon key ships in the app binary by design). After the v1 fixes, that boundary is now sound.
- Edge functions hold the service-role key (never shipped to client) and all seven verify the caller's JWT and role before acting.
- Manager-only money operations run through `SECURITY DEFINER` RPCs that check `is_venue_manager()`.

### 2.2 Multi-tenancy model

- Tenant root: `venues`. Users attach via `memberships (user_id, venue_id, role)`; roles in use are `manager` and `employee`, plus a global `system_admins` table.
- `venue_id` with `ON DELETE CASCADE` on all tenant tables. **`shift_costs.venue_id` now has a foreign key** (added in the v1 fix; previously it had none, allowing orphan rows).
- Three helper predicates drive RLS: `is_system_admin()`, `is_venue_member(venue_id)`, `is_venue_manager(venue_id)`. **v1 change:** write policies that used to use the role-blind `is_venue_member()` for everything now use `is_venue_manager()` for destructive/sensitive operations.
- Roles are still **not** in the JWT (the custom access-token hook is unconfigured), so authorization still costs a `memberships` lookup per check — including up to 5 sequential queries on app cold start. This is a performance item (P2), not a security one.

### 2.3 App-side layering

Intended: `screens → cubits → services → Supabase`, and it holds for inventory/shifts/logs/venues. Remaining breaches (unchanged, all P2 cleanup): `AuthCubit` queries tables and manages channels directly with no `AuthService`; `settings_tab.dart` (1,900+ lines) carries its own ad-hoc data layer; only `AuthCubit` uses constructor injection so the other cubits aren't unit-testable without a live backend. Realtime channels are created per-cubit and are properly torn down and re-subscribed on resume.

---

## 3. Security — status after remediation

All seven items below were **fixed this session and applied to production.** Each fix was verified on a local instance by simulating the attack under RLS (`SET ROLE authenticated` + JWT claims) and confirming both that the attack is denied and that legitimate manager/employee flows still succeed.

| # | Original hole | Fix (migration) | Verified outcome |
|---|---|---|---|
| 1 | Any signed-up user could join any venue | `memberships` INSERT now requires `is_venue_manager(target_venue)` (`20260803130000`) | Employee of venue A inserting a membership into venue B → **denied** |
| 2 | All managers' name/email/phone readable unauthenticated | Dropped the `USING (role='manager')` SELECT policy (`20260803130000`) | Anon `SELECT` on manager rows → **0 rows** |
| 3 | `shift_costs` had no RLS at all | Enabled RLS + added `venue_id` FK; reads venue-scoped, writes gated to active-shift members, completed-shift edits via manager RPCs only (`20260803130100`) | Cross-venue read → **0 rows**; cross-venue write → **denied** |
| 4 | `stock_warning_thresholds` cross-tenant `USING(true)` | Reads venue-member, writes manager-only (`20260803130200`) | Cross-venue read → **0 rows**; write → **denied** |
| 5 | `update_shift_starting_money` bypass on NULL-opener shifts | Added venue-membership check + made opener/closer/manager guard unconditional (`20260803130300`) | Outsider on a NULL-opener shift → **"Not a member of this venue"** |
| 6 | Shift financials client-computed and server-trusted | `end_shift_at_server_time` recomputes `cost`/`expected_money` from tables and ignores client args; a `BEFORE INSERT` trigger validates each sale's price against item/serving-option prices (`20260803130400`); client-side sum helpers removed | Bogus client values (0, 99999) → server stored **10 and 14**; mispriced sale → **rejected**; correct-price sale → **accepted** |
| 7 | Employees had manager-level DB power | Delete/rename/reprice inventory, delete shifts, edit venue metadata, edit serving-option prices, and snapshot corrections are now manager-only; a column-guard trigger keeps employee quantity/order edits (sell/restock/transfer) working; atomic RPCs hardened (`search_path` + revoke from anon) (`20260803130500`) | Employee delete & price-edit → **denied**; quantity adjust → **succeeds** |

**App-side companion changes (committed, on `origin/main`):** `endShift` no longer sends client-computed financials; `_recordSaleWithCubit` is now awaited and surfaces a failed sale row to the user instead of silently swallowing it (previously a source of silent revenue loss).

### 3.1 Security items still open (were "🟠" in v1, not part of the 7)

These are lower-severity and were not in the requested fix set:

- `inventory_logs`: INSERT policy doesn't check `active = true` or role (a deactivated user could still forge audit rows); managers can DELETE audit rows; `item_name`/`quantity`/`employee_name` are client-controlled.
- `must_change_password` is user-metadata the user can clear themselves.
- No CHECK on `memberships.role` (default `'member'`, a value nothing handles) or `shifts.status`. (v1's fixes did add CHECK + NOT VALID constraints on `shift_sales` quantity/price.)
- Money is `numeric(10,2)` in most tables but `double precision` in `shift_costs.amount` and `stock_warning_thresholds` — float rounding in cash math.
- Nothing prevents two concurrent `in_progress` shifts per venue except Dart (`maybeSingle()`, which crashes if violated).
- No RLS test suite / pgTAP / CI, and `SCHEMA.md` still asserts guarantees ("RLS on all tables", "no cross-venue access") — the latter is now actually true, but the doc predates the fixes and should be refreshed.

---

## 4. Data lifecycle — the 7-day deletion problem (still open)

Two pg_cron jobs (`20260412120000`, `20260413120000`) still hard-delete, nightly, across **all venues**:
- `inventory_logs` older than 7 days — the entire audit trail;
- completed `shifts` older than 7 days — cascading away `shift_sales`, `shift_costs`, snapshots, and adjustments.

After 8 days a café retains zero sales records, zero cash reconciliation, zero cost history, no audit log. For a paid business/accounting tool this is product-breaking, and it isn't needed for cost reasons (see §6 — even years of full history fit inside Pro's 8 GB).

**Recommendation (P0 for a real launch, though not a security issue):** drop both purge jobs, or extend to 12+ months / make per-venue configurable; if old rows must leave hot tables, move them to archive tables instead of deleting.

---

## 5. App Store readiness (app-side, still open)

1. **Bundle ID is `com.example.baristrator`** — Apple auto-rejects `com.example.*`. Touches iOS project files, Android Gradle, both deep-link manifests, and the Supabase redirect-URL allowlist.
2. **Self-serve account deletion** — Apple requires it for apps with accounts; only admin/manager-initiated deletion exists.
3. **36 raw `print()` calls** ship in release builds, logging emails and user IDs (`auth_cubit.dart`, `login_screen.dart`). Services already use `debugPrint`; convert the rest.
4. **Sessions on shared café tablets** — refresh tokens persist in plain SharedPreferences/NSUserDefaults (not Keychain) and never expire. Consider `flutter_secure_storage` and a `[auth.sessions]` inactivity timeout.
5. **Multi-venue is structurally unsupported** — `maybeSingle()` on the membership lookup means a person attached to two cafés gets an exception and **cannot log in at all**. `venueId` is threaded as a constructor arg through the whole widget tree, so adding a venue picker is a routing restructure. Fix before any customer owns two cafés.
6. Currency `KM` and Bosnian strings are hardcoded in ~45 call sites and inside DB RPCs — fine for a Bosnia-only launch, a migration if you expand.
7. App is fully online-only (no connectivity detection, queue, or cache). Acceptable for v1; the awaited-sale fix from this session removes the worst silent-failure case.

---

## 6. Scaling & what you'll pay Supabase

### 6.1 Workload model

Per café: ~5–15 accounts, 1–3 devices open during a shift, 1–3 shifts/day, a few hundred sale/stock events/day. Rows are small; no file-storage usage at all.

| Scale | Accounts (MAU) | Concurrent realtime connections | DB growth (if purge removed) |
|---|---|---|---|
| 5 cafés | ~50 | ~10–15 | ~MBs/year |
| 25 cafés | ~250 | ~50–75 | tens of MB/year |
| 100 cafés | ~1,000 | ~200–300 | ~100–300 MB/year |
| 500 cafés | ~5,000 | ~1,000–1,500 | ~1–2 GB/year |

### 6.2 Supabase pricing (verified Aug 2026)

- **Free ($0):** 50k MAU, 500 MB DB, 5 GB egress, 200 realtime connections, 2M messages — but pauses after 1 week idle and has no real backups. Dev only.
- **Pro ($25/mo):** 100k MAU, 8 GB DB (then $0.125/GB), 250 GB egress (then $0.09/GB), 500 realtime connections (then $10 per 1,000), 5M realtime messages (then $2.50/M), 2M edge-function invocations, 7-day backups, $10 compute credit (one Micro instance).
- Compute add-ons: Micro $10 → Small $15 → Medium $60 → Large $110/mo.
- Point-in-Time Recovery: $100/mo (7-day window). Team plan $599/mo (SOC2, 14-day backups) — not needed.

### 6.3 What that means

- **Launch → ~100 cafés: $25/month, flat.** Every quota is comfortably inside Pro (MAU headroom ~100×, DB ~25×). Included Micro compute handles it, *provided* the missing indexes are added.
- **First real cost trigger:** realtime connections (each open app = 1). You cross Pro's 500 around 150–250 cafés → +$10/mo per extra 1,000. Trivial.
- **Second trigger:** compute — around a few hundred cafés, Micro → Small ($15) or Medium ($60), driven more by query efficiency than raw load.
- **~500 cafés: ~$100–200/month total.** Per-café cost stays under $0.50/month.
- **Do not keep the 7-day purge for cost reasons** — years of full history for 100 cafés fits in Pro's 8 GB.
- When cafés depend on you for cash reconciliation, consider PITR ($100/mo) — likely your biggest single line item, and optional.

### 6.4 Performance items affecting when you need bigger compute (still open)

- **Missing indexes:** composite for the main inventory screen `(venue_id, location, inventory_type, display_order)`; `employee_logout_signals(user_id)`; unindexed FKs (`shifts.opened_by_user_id`, `shift_sales.inventory_item_id`, etc.); nothing supports the nightly retention scan.
- **RLS policy cost:** the v1 fixes wrap their new predicates as `(SELECT is_venue_manager(...))` so they cache per-statement, but the **original** initial-schema policies still call `is_venue_member()` unwrapped (per-row). Wrapping those is the cheapest large perf win.
- **JWT claims:** enabling `custom_access_token` to embed role+venue would remove the 3–5 sequential membership queries per login/resume and simplify policies.
- **Chatty client patterns:** per-item snapshot upserts (60 round-trips × twice per shift), one-UPDATE-per-row reordering, full-status refetch on every realtime event, `max_rows = 1000` silently truncating log queries. None block launch; all raise the eventual compute tier.
- `moveStock` is still five sequential calls with no transaction — a mid-sequence failure destroys stock. Should be one RPC.

---

## 7. Updated roadmap

**P0 — DONE this session (security, live in production):**
- ✅ The 7 tenant-isolation & financial-integrity fixes (§3).

**P0 — remaining before a real café's data matters long-term:**
1. Drop or extend the 7-day purges (§4) — currently deleting all history after 8 days.
2. Rotate the service-role key if it matches the live project; strip credentials from `setup-admin-user.sh` and root `README.md`.

**P1 — before App Store submission:**
3. Bundle ID off `com.example.*`; strip `print()` calls; add self-serve account deletion; bump version.
4. Fix `maybeSingle()` membership lookup (multi-venue crash → picker or clear error).
5. Add the missing indexes and wrap the original RLS predicates in `(SELECT …)`.

**P2 — soon after launch:**
6. RLS test suite (pgTAP) + CI; a staging Supabase project with iOS build separation.
7. Session hardening for shared tablets (secure storage, inactivity timeout).
8. Consolidate dead/duplicate model surface (unused `employees` table vs memberships, `deleted_user_notifications`, unused `sell_serving_atomic`, role CHECK, money-type unification).
9. Shared auth module for the 7 edge functions; pin dependency versions; refresh `SCHEMA.md`/`EDGE_FUNCTIONS.md` to reality (including that cross-venue access is now genuinely blocked).

---

## 8. Bottom line

The architecture was right from the start, and as of this session the tenant-isolation and financial-integrity holes that made it unsafe for multiple cafés are closed at the database level and applied to production — verified by simulating each attack under RLS. What stands between you and the App Store is now operational and packaging work, not security: stop deleting all history after 7 days, remove the committed credentials, take the bundle ID off `com.example.*`, and handle the two-cafés-per-user login case. Cost remains a non-issue — $25/month until you are well past a hundred cafés. The next highest-value move is dropping the 7-day purge (a one-line-per-job migration) so your customers actually keep their books.
