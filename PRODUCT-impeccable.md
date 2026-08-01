# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

Two primary, in-venue users with distinct role-scoped flows:

- **Managers / owner-managers** of a single café or bar: configure inventory, open and close shifts, manage employees, and correct stock, sales, and opening-snapshot errors. They need accurate money and stock accounting with little friction.
- **Front-line employees** working an active shift: operate the bar during service — record sales, adjust bar stock, and handle made-to-order items. They act within permissions the manager controls (e.g. who can close a shift).

A third, non-venue role — **system admins** — provisions venues and managers from the backend; they are not the daily in-app audience.

Both manager and employee work happens **on-site during service, on a phone**, often mid-task.

## Product Purpose

Baristrator is a multi-tenant SaaS for **inventory and shift-control management** in cafés and bars. It lets a venue:

- track stock across two physical locations — **Šank (bar)** and **Skladište (storage)** — as distinct quantities;
- run **shifts (smjena)**: open with starting cash, record sales and costs during service, control who may close, and reconcile at the end;
- keep inventory correct by classifying every change as an explicit business event, and by correcting mistakes without corrupting shift revenue;
- manage employees, stock-warning thresholds, and an activity log (**Zapisnici**).

Success is accurate, trustworthy stock and shift accounting that a busy manager or employee can keep correct in seconds.

## Positioning

The differentiator is that **inventory and shift accounting are one system, built on a first-class bar-vs-storage split**. Every quantity change is recorded as a specific business event — **Nabavka** (delivery in), **Prodaja** (sale, which feeds shift revenue), **Premještaj** (bar↔storage transfer), or **Ispravka** (correction, which must *not* count as a sale) — so shift reconciliation is driven by intent rather than guessed from raw numbers. Combined with strict per-venue tenant isolation and role-scoped permissions, this targets small, single-venue hospitality operations in the regional (Bosnian) market rather than generic global POS/inventory tools.

## Operating Context

- **Where:** on the floor of a café/bar during service; mobile, frequently one-handed and interrupted.
- **Locale:** Bosnian-language UI; **KM (BAM)** currency. Regional single-market focus.
- **Tenancy:** each venue is an isolated tenant; a user only ever sees their own venue's data.
- **Shift ritual:** open a shift with starting money → record sales and costs, restock the bar from storage (usually done by employees) → close and reconcile. Opening stock is captured as a snapshot; corrections during an active shift are important because they affect the shift's math.
- **Inventory model:** items are either **Za prodaju** (sellable, has a price) or **Materijal** (consumable/operational, no price); liquids sell by serving/pour options. **Priprema po narudžbi** (made-to-order) menu items are revenue-only with no tracked stock.

## Capabilities and Constraints

**Confirmed capabilities**
- Role-based access: system admin, manager, employee — each with scoped flows and permissions (e.g. "who can close the shift").
- Inventory across bar and storage with separate quantities; per-item actions: add (Nabavka), remove (Prodaja), move (Premještaj), and correct (Ispravi stanje) for stock / sale / opening-snapshot.
- Item types Za prodaju vs Materijal; liquid sellables priced per serving option; made-to-order menu items (revenue only).
- Shifts: start money, in-shift sales and cost entries, close-permission control, end-of-shift reconciliation, recent-shift history, opening snapshots.
- Employee management, low/critical stock-warning thresholds, activity logs (Zapisnici).

**Technical constraints**
- Flutter client with BLoC/Cubit state management; currently a Material-based UI.
- Supabase backend: PostgreSQL + Auth + Storage, secured with Row-Level Security; privileged actions via Edge Functions. Core entities: venues, memberships, employees, inventory_items, shifts, shift_inventory_snapshots.

**Durable terminology (Bosnian — preserve exactly):** Šank (bar), Skladište (storage), Smjena (shift), Za prodaju (sellable), Materijal (consumable/operational), Priprema po narudžbi (made-to-order), Nabavka (procurement / add stock), Prodaja (sale), Premještaj (transfer), Ispravi stanje (correct stock), Zapisnici (logs).

**Explicitly open / noted state**
- Platform is recorded as `adaptive` (target: iOS and Android with a per-OS design language). The current build renders a single Material design; genuine per-OS adaptation is a stated direction, not yet implemented.
- Bosnian-only, single-region (KM) is a **durable, deliberate constraint** — not a placeholder for future localization.

## Brand Commitments

- **Name:** Baristrator.
- **Voice:** plain, operational Bosnian — direct, task-focused labels; no marketing tone inside the app.
- No logo, brand palette, typography, or identity assets have been confirmed as binding. (A coffee-motif background and the sample venue name "Bordeaux" appear in code as test/decorative material, not confirmed brand commitments.)

## Evidence on Hand

- A real, working codebase: Flutter app at `app/baristrator/`, Supabase backend at `backend/` with schema documented in `backend/SCHEMA.md`.
- **No** real customers, testimonials, usage metrics, press, or pricing exist yet — "Bordeaux" and seeded users are development data. Future work must not fabricate customers, numbers, or proof.

## Product Principles

1. **Money-affecting actions favor accuracy over speed** — every stock change is an explicit, correctly-attributed event, so shift accounting is trustworthy.
2. **The bar/storage split is first-class** — both locations stay legible everywhere, and add/remove/move/correct always respect the two-slot model.
3. **Role-appropriate surfaces** — managers and employees each see flows scoped to what they do and are permitted to do within their venue.
4. **Regional fit is core** — Bosnian language and KM currency are foundational, not an afterthought.
5. **Multi-tenant trust** — strict per-venue isolation; a user never sees another venue's data.
