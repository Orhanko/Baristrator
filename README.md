# Baristrator

Inventory and shift control for cafés and bars. Staff track stock on the bar
(Šank) and in the storeroom (Skladište), run cash shifts with sales, costs and
an end-of-shift reconciliation, and every stock movement lands in an audit log.
Managers see the whole venue live from their phone instead of counting on paper.

The app is a Flutter mobile client on a multi-tenant Supabase backend. The UI is
in Bosnian and amounts are in KM. Website: [baristrator.ba](https://baristrator.ba).

<p>
  <img src="store-assets/google-play/snimak-01-light.png" width="240" alt="Bar stock for a venue, split into items for sale and materials">
  <img src="store-assets/google-play/snimak-02-light.png" width="240" alt="Total stock per item across bar and storeroom">
  <img src="store-assets/google-play/snimak-03-light.png" width="240" alt="Closed shift report with the cash reconciliation">
</p>

## What it does

- **Stock** on the bar and in the storeroom, with transfers between them,
  per-item low-stock thresholds, and corrections for mis-entered deliveries,
  sales and opening quantities.
- **Shifts**: staff open a shift with counted starting cash (capturing an
  opening stock snapshot), record sales and costs, and close it by counting the
  drawer. The report shows the surplus or shortfall, and managers can still
  correct a closed shift's sales.
- **Audit log** (Zapisnici) of every stock change, grouped by day.
- **Three roles**, each with its own app shell: system admin (creates venues
  and their managers), manager/owner, and employee.
- **Accounts** are created by an admin or manager; the first login forces a
  password change and acceptance of the terms. Users can delete their own
  account from inside the app.

## Stack

| Layer | Technology |
|---|---|
| Mobile app | Flutter, BLoC/Cubit (`flutter_bloc`), `supabase_flutter` |
| Database | Postgres on Supabase, Row Level Security on every tenant table, SQL migrations |
| Server logic | Postgres functions for multi-step writes, Supabase Edge Functions (TypeScript) for privileged actions such as creating and deleting users |
| Tests | Flutter unit and widget tests; pgTAP tests for RLS tenant isolation, shift snapshot atomicity and account deletion |
| Website | Static HTML/CSS in `site/` |

A few design decisions worth reading:

- [`rls_tenant_isolation_test.sql`](backend/supabase/tests/rls_tenant_isolation_test.sql):
  each venue is a tenant, and these tests pin down that no role can read or
  write another venue's data.
- [`20260812120000_atomic_shift_snapshots.sql`](backend/supabase/migrations/20260812120000_atomic_shift_snapshots.sql):
  opening a shift and writing its stock snapshot happen in one transaction,
  replacing a per-item client loop that could leave a shift half written.
- [`delete-own-account`](backend/supabase/functions/delete-own-account/):
  re-verifies the password, then removes the user's data in a single
  transaction.

## Repository layout

```
app/baristrator/   Flutter app (lib/bloc, lib/screens, lib/services, lib/widgets, test/)
backend/           Supabase project: migrations, Edge Functions, pgTAP tests, scripts
site/              baristrator.ba landing page and legal pages
docs/              Product brief (PDF), user guide, privacy policy, terms, design notes
store-assets/      Google Play listing graphics and screenshots
```

## Running it locally

Requires Flutter, Docker and the [Supabase CLI](https://supabase.com/docs/guides/cli).

```bash
# 1. Backend: start Supabase and apply every migration
cd backend
supabase start
supabase db reset

# 2. Create a system admin with your own email and password
ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='choose-one' ./scripts/setup-admin-user.sh

# 3. Serve the Edge Functions (separate terminal)
supabase functions serve --no-verify-jwt

# 4. App, pointed at the local backend
cd ../app/baristrator
flutter pub get
flutter run -t lib/main_local.dart                    # iOS Simulator / desktop
flutter run --flavor local -t lib/main_local.dart     # Android
```

Sign in with the admin account, create a venue and its manager, and continue
from there. More detail: [backend/README.md](backend/README.md) and
[backend/EDGE_FUNCTIONS.md](backend/EDGE_FUNCTIONS.md).

## Tests

```bash
(cd app/baristrator && flutter test)    # Flutter unit and widget tests
(cd backend && supabase test db)        # pgTAP database tests (needs supabase start)
```
