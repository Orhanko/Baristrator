# Baristrator — Product Description

Baristrator is a multi-tenant Flutter mobile app backed by Supabase that lets cafés and bars track stock across a bar (Šank) and a storeroom (Skladište), run cash shifts (smjene) with sales, costs and end-of-shift reconciliation, and keep an audit log of every stock movement. It reduces significantly the manager or owner of the cafe time when calculating the shift. There is no need for paper in terms of writing down the every single article in the cafe. There is no more mess with all of the paperwork, everything is stored on the mobile phone, so manager can qucily see the situation about the quantinty of the every single article and to organize better for buying the supplies. The biggest advantage is that the process of ending the shift is accelerated, including the waiters, as well as a very quick review of the completed shift report. Based on this, decisions are made much easier and simpler (because everything takes less time) by the manager for the best and highest quality operation of the coffee shop.

The UI is entirely in Bosnian; money is expressed in KM.

---

## Roles

The app resolves one of three role-scoped shells at startup (`baristrator_bootstrap.dart`, `AuthWrapper`):

| Role | Determined by | Shell |
|---|---|---|
| System admin | row in `system_admins` | `AdminDashboard` |
| Manager / owner | `memberships.role` of `owner`/`manager` | `ManagerDashboard` (5 tabs) |
| Employee | `memberships.role` of `member` | `EmployeeDashboard` (4 tabs) |

---

## Screens

### Authentication

**Login (`login_screen.dart`)** — email + password sign-in against Supabase Auth, with password visibility toggle, inline email/password validation, and a "Zaboravili ste lozinku?" link.

**Forgot password (`forgot_password_screen.dart`)** — takes an email address and triggers a Supabase recovery email ("Pošalji poveznicu"); reports send failures on-screen.

**Password recovery (`reset_password_recovery_screen.dart`)** — entered when the app is opened from a recovery deep link. Sets a new password (min. 6 characters, confirmation must match).

**Forced password change (`force_change_password_screen.dart`)** — shown when the signed-in user carries `must_change_password: true` in their user metadata (set for every manager and employee created via Edge Function). The user cannot reach the app until a new password is saved.

### System admin

**Admin dashboard (`admin_dashboard.dart`)** — list of all venues with name, city/country, and an Aktivan/Neaktivan chip; pull-to-refresh; empty state; button to create a venue; logout.

**Create venue (`create_venue_screen.dart`)** — form for name (required), address, city, country. After creation, offers to add a manager immediately or later.

**Venue details (`venue_details_screen.dart`)** — venue metadata, plus actions: view managers, add manager, enable/disable the venue (disabled venues log their users out), and a destructive "Obriši ugostiteljski objekat" flow.

**Managers list (`managers_list_screen.dart`)** — managers for a venue with created-at date and active state; delete a manager (via Edge Function).

**Add manager (`add_manager_screen.dart`)** — full name, email, phone, and an initial password (min. 6 chars). Creates the auth user, membership, and the forced-password-change flag.

### Manager shell — 5 tabs

**1. Početna (`manager/tabs/home_tab.dart`)** — the operational inventory screen, shared with employees.

- Bar/storage toggle in the app bar; items listed per location with quantity and unit.
- Filter by type (Za prodaju / Materijal), by category (Topli napitci, Gazirano piće, Negazirano piće, Žestoko piće, Alkoholno piće, Ostalo), free-text search, and sorting (default / name A→Ž / Ž→A / category), with a sort-and-filter sheet.
- Drag-to-reorder items (persisted as `display_order`), with batched pending changes confirmed or cancelled together ("Potvrdi promjene" / "Odustani").
- Per-item quick actions and a "more options" sheet:
  - **Stigla je roba** — add stock (Nabavka).
  - **Prodano / Ukloni zalihe** — remove from the bar; counts as a sale of the active shift when the item is sellable, otherwise a plain removal (breakage, waste).
  - **Premjesti u skladište / u šank** — transfer between the two locations, with a dual-quantity preview of both sides before confirming.
  - **Ispravi stanje** — correction chooser offering three distinct corrections: wrongly recorded stock intake, wrongly recorded sale (manager-only), and wrong opening-shift quantity. Corrections are explicitly *not* recorded as sales.
- Liquid sellables (unit `L`) sell by serving option — the user picks a pour size before recording the sale.
- Live refresh via Supabase Realtime, with a "Osvježeno: …" timestamp and pull-to-refresh; item editing is gated on role and active-shift state.

**2. Total (`manager/tabs/total_stock_overview_tab.dart`)** — combined bar + storage stock per item ("Ukupno stanje"), with search, category filter, and sorting by name or quantity.

**3. Smjene (`manager/tabs/shifts_tab.dart`)**

- Active-shift card: date, start time, running duration, who opened it, starting cash.
- **Započni smjenu** — opens a shift with a starting cash amount (KM); captures an opening stock snapshot.
- **Promijeni početni novac** — correct the starting cash of the open shift.
- **Tko može zatvoriti smjenu?** — pick "Samo ja (samo otvaratelj)" or a specific colleague who may also close it.
- Sales recording during the shift, including made-to-order ("Priprema po narudžbi") items that carry revenue but no tracked stock.
- **Troškovi smjene** — cost entries typed as "Povlačenje iz kase" (cash withdrawal) or "Neplaćena konzumacija" (unpaid consumption); add, edit, delete, each recalculating the shift total.
- **Završi smjenu** — shows starting cash and recorded costs, asks for the counted cash in the drawer, then reconciles.
- **Nedavne smjene** — recent shift history (see below).
- A green dot on the tab icon indicates a shift is currently open.

**Recent shifts (`manager/shifts/manager_recent_shifts_screen.dart` + `widgets/shift_history.dart`)** — completed shifts with a Smjena u redu / Višak / Manjak verdict. Opening a shift shows start/end times, who opened it, the designated helper ("Ispomoć"), and a full reconciliation: starting cash → gross sales → costs → calculated amount → actual counted cash → difference. From here a manager can add a forgotten sale, apply a manager sale correction ("Ispravka prodaje (menadžer)"), add/edit/delete forgotten costs, adjust the recorded starting or total money, and delete a completed shift.

**4. Zapisnici (`manager/tabs/logs_tab.dart`)** — activity log of stock and cash events grouped by day.

- Entry types: Dodavanje, Uklanjanje, Premještanje, Ispravka zaliha, Smjena – gotovina (including starting-money changes).
- Filters as bottom sheets: by employee ("Svi zaposlenici"), by action, plus period and sort (Najnoviji/Najstariji prvo; Svi datumi / Danas / Zadnjih 7 dana / Ovaj mjesec).
- Individual entries can be deleted, with confirmation.
- Employees see the same screen restricted to their own entries ("Moji zapisnici").

**5. Postavke (`manager/tabs/settings_tab.dart`)** — hub with these sub-screens:

- **Lični podaci** (`personal_info_screen.dart`) — change display name; change password (current password is verified by re-authenticating before the change).
- **Roba i materijal** — create inventory items: type (Za prodaju with a price / Materijal without), category, name, opening quantity for *both* bar and storage, unit, price, and — for litre-based sellables — a list of serving options with size in litres and price in KM.
- **Priprema po narudžbi** — create made-to-order menu items (price required, no tracked stock).
- **Uredi artikle** — edit or delete existing items, with a Šank/Skladište segmented picker.
- **Upravljanje zaposlenicima** — list of employees and managers; add an employee (full name, email, password) or another manager; delete either. Deleting is blocked while that employee's shift is active.
- **Upozorenja za zalihe** — per-item "Kritični prag" and "Niski prag" thresholds, saved together.
- Light/dark/system theme control and logout.

### Employee shell — 4 tabs

**Početna** — the same inventory screen as the manager's, with editing restricted; sale corrections and opening-snapshot corrections are manager-only.

**Smjene (`employee/tabs/employee_shifts_tab.dart`)** — start a shift, view the active shift, record sales, add shift costs, choose who may close the shift, change the starting money. Closing is disabled ("Onemogućeno") when the employee is not the opener or the designated helper. Starting money can be shown as "Sakriveno". On closing, the employee sees a confirmation rather than the reconciliation figures ("Obratite se Vašem nadređenom za pregled rezultata smjene").

**Zapisnici** — own log entries only.

**Postavke (`employee/tabs/employee_settings_tab.dart`)** — personal info (name/password), theme, logout.

---

## Main flows

**Venue provisioning (system admin)** — log in → create venue → add manager (auth user + membership + forced password change) → manager logs in, is forced to set a password, lands on the manager dashboard.

**Setting up inventory (manager)** — Postavke → Roba i materijal → add items with type, category, unit, price, and opening quantities in both bar and storage; add serving options for litre-based drinks; add made-to-order items under Priprema po narudžbi; set warning thresholds under Upozorenja za zalihe.

**Running a shift** — Smjene → Započni smjenu with counted starting cash (opening snapshot captured) → during service, sales are recorded from Početna (bar removals of sellable items) and from the shift screen (made-to-order items); costs are logged as cash withdrawals or unpaid consumption; the bar is restocked from storage via Premjesti → Završi smjenu, count the drawer, and the app computes starting cash + sales − costs versus counted cash and reports Višak/Manjak.

**Correcting mistakes** — from an item's "Ispravi stanje": a mis-entered delivery is subtracted without being counted as a sale; a mis-recorded sale is corrected by a manager and the shift total is recalculated; a wrong opening quantity updates the shift's start snapshot (and optionally bar stock). After a shift is closed, a manager can still add forgotten sales/costs or fix the starting/total money from Nedavne smjene.

**Staff management** — manager adds employees with an initial password; the employee is forced to change it on first login. Removing an employee or manager deletes the auth user via an Edge Function and signs them out. Disabling or deleting a venue signs all of its users out with an explanatory dialog.

**Session enforcement** — Realtime subscriptions on venues, memberships, shifts, and inventory push changes to the app; if a venue is disabled or an account deleted while the user is signed in, the app shows "Pristup onemogućen" / "Račun obrisan" and logs the user out. Channels are torn down and recreated when the app returns from the background.

---

## Platform & OS requirements

- **Client:** Flutter (Dart SDK `>=3.0.0 <4.0.0`), Material 3, `flutter_bloc` (Cubits) for state, `intl` for formatting. App version `1.0.0+1`.
- **Orientation:** locked to portrait.
- **iOS:** deployment target **13.0**. Launcher icons generated for iOS (light + dark variants).
- **Android:** `compileSdk` / `minSdk` / `targetSdk` inherit the Flutter defaults; requires `INTERNET`. Two product flavors — `production` ("Baristrator") and `local` ("Baristrator Local", applicationId suffix `.local`). Deep-link intent filter for scheme `com.example.baristrator`, host `auth-callback` (used for password recovery).
- **Other platforms:** `web/`, `macos/`, `windows/`, and `linux/` runner directories are present and the entrypoints document running on desktop/web, but only Android and iOS have icon and deep-link configuration.
- **Backend runtime:** Supabase (PostgreSQL + Auth + Realtime), Edge Functions on Deno. Local development uses the Supabase CLI with Docker; `lib/main_local.dart` targets a local stack (`10.0.2.2` on the Android emulator, `127.0.0.1` otherwise).
- **Configuration:** Supabase URL and anon key default to the hosted project and can be overridden with `--dart-define=SUPABASE_URL=…` / `SUPABASE_ANON_KEY=…`.

---

## External services

**Supabase** is the only third-party runtime dependency:

- **Auth** — email/password sign-in, password recovery email with deep-link redirect, re-authentication when changing a password, `must_change_password` user metadata.
- **PostgreSQL** — tables include `system_admins`, `venues`, `memberships`, `employees`, `inventory_items`, `inventory_serving_options`, `inventory_logs`, `stock_warning_thresholds`, `shifts`, `shift_sales`, `shift_inventory_snapshots`, `shift_sale_adjustments`, `shift_starting_money_adjustments`, `deleted_user_notifications`, `employee_logout_signals`. Row-Level Security enforces per-venue isolation via `is_system_admin()`, `is_venue_member()`, and `is_venue_manager()`.
- **Postgres RPCs** for atomic money/stock operations: `sell_serving_atomic`, `adjust_inventory_quantity_atomic`, `end_shift_at_server_time`, `add_shift_cost_and_refresh`, `update_shift_cost_and_refresh`, `delete_shift_cost_and_refresh`, `apply_shift_sale_adjustment`, `update_shift_start_snapshot`, `update_shift_starting_money`, `update_shift_total_money`.
- **Realtime** — enabled on `venues`, `memberships`, `shifts`, and `inventory_items`.
- **Edge Functions** (service-role, Deno) — `create-venue-manager`, `create-employee`, `delete-manager`, `delete-employee`, `delete-venue`, `logout-manager`, `logout-employee`.
- **pg_cron** — scheduled purges keeping `inventory_logs` and `shifts` to a 7-day retention window.

No payment, analytics, push-notification, or other third-party SDK is present in the app.

---

## Also in the repository

`site/` — the published website, live at https://baristrator.ba. A static page in Bosnian (`index.html`) plus three supporting pages, each in its own folder so the address stays clean: `o-proizvodu/` (impresum), `politika-privatnosti/`, and `uslovi-koristenja/`. No build step and no dependencies; the folder's contents are the whole site. It is not wired to the app or the backend. See `site/README.md`.

Two earlier marketing folders, `landing/` and the concept gallery `landing-v2/`, were removed once `site/` was chosen. They remain in git history.
