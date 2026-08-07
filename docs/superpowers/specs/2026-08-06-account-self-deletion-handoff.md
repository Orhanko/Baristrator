# Account self-deletion — what still needs a human

**Branch:** `feat/account-self-deletion`
**Status:** implemented, reviewed, all automated checks green. Not yet verified on a device.

This file records what the automated suites do **not** cover, so nothing here gets mistaken
for tested. Everything else is in git.

## What is verified, and by what

| Area | Covered by | Runs again automatically |
|---|---|---|
| The two RPCs, all deletion cases, locking, PII scrub | 37 pgTAP assertions in `backend/supabase/tests/account_self_deletion_test.sql` | Yes — `supabase test db` |
| Error-code → Bosnian mapping, response guards | 17 Dart tests in `app/baristrator/test/services/account_service_test.dart` | Yes — `flutter test` |
| Confirmation sheet: variants, blocker, double-submit, back-button, teardown ordering | 11 widget tests in `app/baristrator/test/widgets/delete_account_sheet_test.dart` | Yes — `flutter test` |
| Edge Function HTTP contract: password check, both blockers, self-delete, venue cascade | 7 cases in `backend/scripts/smoke-delete-own-account.sh` | **No — manual** |

Totals at time of writing: 56 pgTAP assertions across two files, 78 Flutter tests.

## Not covered by anything

**The Edge Function's server-fault paths.** All six `preview_failed` / `delete_failed` returns
fire only on real infrastructure faults — a failed `system_admins` lookup, a failed membership
fetch, a failed auth delete. A healthy stack cannot produce them without fault injection, so
they have no coverage at all. This is exactly how a wrong HTTP status survived on six separate
lines until the final review. **Do not read a green smoke run as evidence about error paths.**
Closing this properly needs a fault-injection harness stubbing the admin client.

**Everything in the checklist below** — the app has never been run.

## Running the app against local

The app defaults to the **remote** project. Nothing in this feature exists there until you
deploy, so a fresh checkout tapping "Obriši nalog" gets `Nešto nije u redu. Pokušajte ponovo.`
— that is PostgREST returning `PGRST202` for a function that was never pushed, not a bug.

Test against local first. The local database has the schema but **no users** — `supabase db reset`
wipes them — so seed it:

```bash
cd backend && bash scripts/seed-deletion-testing.sh
```

That creates two venues and five accounts (password `test1234`) shaped for the cases below, and
prints the mapping. Re-run it any time to reset.

Then, in **two** terminals:

```bash
# terminal 1 — the deletion itself is an Edge Function, not an RPC.
# Without this the sheet opens fine and then the delete fails.
cd backend && supabase functions serve delete-own-account --no-verify-jwt

# terminal 2
cd app/baristrator && flutter run \
  --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
  --dart-define=SUPABASE_ANON_KEY=<ANON_KEY from: supabase status -o env>
```

## Manual checklist

Run against `feat/account-self-deletion` with the local stack up and both terminals running.

1. **Employee, no open shift.** Log in → Postavke → Lični podaci → "Brisanje naloga" → "Obriši
   nalog". The sheet should state only the personal consequence, with a password field. Enter the
   correct password. Expect: confirmation dialog, then the **login screen** — not stranded on
   Lični podaci. This is the `popUntil` + `completeSelfDeletion()` path, and it is the one most
   likely to misbehave in a way no widget test can catch.

2. **Employee with an open shift.** Same navigation. Expect a blocker message and **no password
   field** at all.

3. **Sole manager.** Expect the sheet to name the venue and its active-employee count. Complete
   the deletion. With another employee of that venue signed in on a second device, confirm they
   get the "Račun obrisan" dialog and are logged out.

4. **Wrong password.** Confirm it shows `Lozinka nije tačna.` inline and does **not** navigate
   away or tear down the session.

5. **Double-tap** "Obriši nalog" on the danger-zone button while the preview is loading —
   should be inert.

### Watch for one thing in particular

In case 3, `completeSelfDeletion()` awaits two realtime `unsubscribe()` calls on a session whose
auth user was just destroyed. If the socket is nominally connected while the server has already
dropped the channel, each call can burn its 10s default timeout — leaving the user staring at the
home screen of a deleted account for ~20s. If that happens, emit `AuthUnauthenticated` *before*
unsubscribing.

## Running the smoke script

```bash
cd backend
supabase functions serve delete-own-account --no-verify-jwt   # terminal 1
bash scripts/smoke-delete-own-account.sh                      # terminal 2
```

`--no-verify-jwt` is **local only**: local GoTrue signs user tokens ES256 while the CLI edge
runtime verifies the legacy HS256 secret. It skips nothing real — the function verifies the JWT
itself via `auth.getUser()`. Never set `verify_jwt = false` in `config.toml` to "fix" this; that
would ship an actual hole.

## Deploying

```bash
cd backend
supabase db push
supabase functions deploy delete-own-account
```

Then confirm the security boundary actually holds on the deployed database:

```sql
SELECT has_function_privilege('authenticated',
  'public.delete_own_account_data(uuid)', 'EXECUTE');
-- must return false
```

That revoke is the whole security boundary. Without it any authenticated client reaches venue
destruction through PostgREST, skipping the password check entirely.

## Known gaps, deliberately not fixed here

- **`delete-manager` and `delete-employee` have a latent bug.** They hard-delete a membership and
  null only `opened_by_user_id` and `invited_by` — never `close_shift_allowed_user_id`, never
  `inventory_logs`, never the `employees` row. So they can strand personal data and cause a
  failed auth delete. Self-deletion now handles all of this correctly; those two do not. Worth
  its own fix.
- **`admin_service.dart` and `manager_service.dart` check `response.status != 200` after
  `functions.invoke`.** That branch is unreachable: `functions_client` throws `FunctionException`
  on any non-2xx rather than returning it, so the intended error messages never display. Every
  Edge Function call in those files is affected. `account_service.dart` does it correctly and can
  serve as the model.
- **Offline employees miss the logout signal** in a venue cascade. The signal rows cascade away
  with the venue, so anyone not connected during the ~2s window never receives it. Pre-existing
  `delete-venue` behaviour; self-deletion will make it more frequent.
- **Any future table with an `auth.users` reference and no `ON DELETE` clause** silently breaks
  self-deletion at the auth step, *after* the transaction has committed. Currently only three
  columns qualify and all three are handled.
