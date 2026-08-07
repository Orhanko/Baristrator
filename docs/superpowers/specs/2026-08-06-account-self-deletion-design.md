# Self-service account deletion

**Date:** 2026-08-06
**Status:** Approved, ready for implementation

## Why

App Store Review Guideline 5.1.1(v) requires any app that supports account creation to
offer account deletion from inside the app. Baristrator currently has no such path:
accounts are removed only by a manager or system admin through
`delete-employee` / `delete-manager`. This blocks release.

The hard part is not the deletion, it is the open shift. Baristrator allows exactly one
`in_progress` shift per venue (enforced by the partial unique index
`shifts_one_in_progress_per_venue`), and that shift holds cash and stock counts that
exist nowhere else until it is closed. Deleting the account that owns an open shift
either destroys those counts or strands the venue, which cannot start a new shift while
a stale one is open.

## Scope

In scope: managers and employees deleting their own account from the app.

Out of scope: system-admin accounts. They are not self-service creatable, so an App
Store reviewer cannot reach one, and deleting one could orphan the platform. The Edge
Function rejects callers listed in `system_admins`.

## Behaviour

Which case applies is decided server-side from the caller's own membership. The request
body never carries a `user_id`.

| Case | Condition | Effect |
|---|---|---|
| **E** | Employee | Delete self only |
| **M1** | Manager, other active managers remain at the venue | Delete self only |
| **M2** | Manager, last active manager at the venue | Delete self, the venue, and all its employees |

M2 mirrors what the system-admin screen already does: `managers_list_screen.dart:92`
deletes every employee of the venue when the last manager is removed. Nobody can
administer a venue with no manager, and its employees cannot meaningfully use it.

### Blocking preconditions

- **E / M1** — blocked if the caller has an `in_progress` shift.
  *"Imate otvorenu smjenu. Zatvorite je prije brisanja naloga."*
- **M2** — blocked if **any** `in_progress` shift exists at the venue, whoever opened it.
  The message names the person holding it. A manager can close any shift
  (`20260303220000_managers_can_always_close_shift.sql`), so this is never a dead end.

Blocking rather than force-closing is deliberate. A force-closed shift would be written
with missing or wrong end-of-shift inventory and cash counts, corrupting the venue's
records. Blocking costs the user one extra step and Apple accepts reasonable
preconditions as long as deletion is reachable in-app.

### What is deleted (E / M1)

- `inventory_logs` where `created_by = <caller>` — hard deleted. This is the only table
  holding a personal name, in the denormalized `employee_name` column.
- `memberships` row for the caller — deleted.
- References set to `NULL`: `shifts.opened_by_user_id`,
  `shifts.close_shift_allowed_user_id`, `memberships.invited_by`.
- The `auth.users` row — deleted.

Completed `shifts` rows survive with `opened_by_user_id` NULL, so the venue keeps its
turnover and cash figures for the days that person worked.

`shift_costs` needs no handling: cost entries are attributed to a shift, not a user, and
the table has no user column, so it holds no personal data.

Current stock levels are unaffected either way — `inventory_items` holds the live
quantity and `inventory_logs` is only the paper trail.

### What is deleted (M2)

1. Insert `employee_logout_signals` rows for every other venue user, then pause ~2s so
   their apps receive the signal and show the existing "account deleted" dialog. The
   listener already exists at `auth_cubit.dart:392`.
2. `DELETE FROM venues WHERE id = ...`. All 11 venue-scoped foreign keys are
   `ON DELETE CASCADE`, so this removes every tenant table row. No hand-written cascade.
3. Delete the `auth.users` row of every user whose only membership was this venue. Users
   who also belong to another venue keep their account and lose only this membership —
   the same rule `delete-venue` applies today.
4. Delete the caller's own `auth.users` row last.

Steps 1 and 2 cannot share a transaction, and the ordering is forced in both directions.
A pause inside a transaction is meaningless — the signal rows are invisible to other
clients until commit, so waiting achieves nothing. And the signals cannot simply be moved
after the delete, because `employee_logout_signals.venue_id` is
`REFERENCES venues(id) ON DELETE CASCADE`: once the venue is gone the insert fails on a
missing foreign key. The signals must therefore be inserted and committed *before* the
transactional delete. This is the ordering `delete-venue` already uses.

### Multiple memberships

The schema permits a user to belong to several venues. Deleting an account means leaving
all of them, so the RPC iterates every active membership and applies the E/M1/M2 rule per
venue. In practice there is one. The confirmation sheet lists whichever venues will be
destroyed.

### Confirmation

The user re-enters their current password, verified server-side before anything is
touched. Both roles authenticate with email and password, so this is uniform.

This is not decoration. In case M2 an unlocked phone is enough to destroy an entire
venue and every employee account in it. Password re-entry is also the pattern App Store
reviewers expect for an irreversible destructive action.

## Architecture

Two pieces: an Edge Function for what only it can do (verify a password, call the auth
admin API) and one transactional RPC for all data work.

The RPC is what makes this safe. The existing admin flow orchestrates deletion from the
Flutter client with `Future.delayed(2 seconds)` between steps
(`managers_list_screen.dart:92-112`). If the app is backgrounded or the network drops
mid-sequence, a venue is left with its employees half-deleted. For self-deletion that is
worse: the person who would have to clean it up is the one being deleted, and they can no
longer log in. A transaction means the data side either completes or does not happen.

### `public.account_deletion_preview()`

`SECURITY DEFINER`, uses `auth.uid()`, granted to `authenticated`. Read-only, no password
required. Returns what the confirmation sheet needs:

```json
{
  "mode": "self" | "venue_cascade",
  "blockers": [{ "code": "active_shift_venue", "shift_holder": "Amina H." }],
  "venues": [{ "id": "...", "name": "Kafe Bar Sarajevo", "employee_count": 4 }]
}
```

### `public.delete_own_account_data(p_user_id uuid)`

`SECURITY DEFINER`, and critically:

```sql
REVOKE EXECUTE ON FUNCTION public.delete_own_account_data(uuid) FROM authenticated, anon;
GRANT  EXECUTE ON FUNCTION public.delete_own_account_data(uuid) TO service_role;
```

Without that revoke, anyone holding a stolen JWT could call the RPC directly through
PostgREST and skip the password check entirely.

Because `service_role` has no `auth.uid()`, the caller's id arrives as `p_user_id` —
derived by the Edge Function from the verified JWT, never from the request body.

The RPC re-runs **every** precondition inside the transaction, not only the data work.
Checking "no shift is open" in the Edge Function and then deleting leaves a
time-of-check/time-of-use gap in which an employee can open a shift that is then
destroyed underneath them. Inside the transaction that cannot happen.

Returns `{ mode, deleted_venue_ids, auth_user_ids_to_delete }`. Precondition failures
`RAISE EXCEPTION` with a machine code in `MESSAGE` and human context in `DETAIL`.

### Edge Function `delete-own-account`

1. Verify JWT, obtain `user.id` and `user.email`.
2. Reject if the caller appears in `system_admins` (`system_admin_forbidden`).
3. Re-verify the password with an anon client:
   `signInWithPassword({ email: user.email, password })`. Failure returns
   `invalid_password`. The resulting session is discarded.
4. Call `account_deletion_preview()` to determine the case and check for blockers. If
   blocked, return the error now — before anyone has been logged out.
5. **Case M2 only:** insert `employee_logout_signals` for the other venue users and pause
   ~2s (see above for why this must precede the delete).
6. Call `delete_own_account_data(user.id)`.
7. Delete each returned auth user via `auth.admin.deleteUser`, the caller **last** — so a
   failure partway through leaves the caller able to log in and retry rather than locked
   out of a half-deleted account.

Step 4 does not make step 6's in-transaction checks redundant. Step 4 exists to avoid
logging employees out for a deletion that was never going to happen; step 6 is what
actually guarantees correctness. A shift opened between the two is caught in the
transaction and aborts the delete, at the cost of having spuriously logged some employees
out. They simply log back in — the signal triggers a dialog and a logout, nothing
destructive — and the venue is untouched.

Cases E and M1 skip step 5 entirely: no other user is affected.

Auth deletion cannot join the transaction. A failure there leaves an auth user with no
memberships, which is harmless (they log in and see nothing), and the function is
idempotent so a retry finishes the job.

### Error contract

The app currently renders `response.data['error']` as a raw string, putting English
server text into a Bosnian UI. This function returns `{ error, code, detail }` with codes
`active_shift_own`, `active_shift_venue`, `invalid_password`, `system_admin_forbidden`,
and Dart maps code to a Bosnian message.

## App changes

- **`lib/services/account_service.dart`** *(new)* — `deletionPreview()` and
  `deleteOwnAccount(password)`.
- **`lib/widgets/delete_account_sheet.dart`** *(new)* — modal sheet showing the
  consequence summary built from the preview (the `venue_cascade` variant names the venue
  and its employee count), a password field, and a destructive confirm button. Blockers
  render above the password field, so someone with an open shift is told to close it
  rather than typing a password only to be rejected.
- **`lib/screens/personal_info_screen.dart`** — a bordered danger section at the bottom
  opening the sheet. This screen is already shared by the manager and employee settings
  tabs (`settings_tab.dart:162`, `employee_settings_tab.dart:111`), so one entry point
  covers both roles.
- On success: a modal confirmation dialog FIRST, then `AuthCubit.completeSelfDeletion()`
  and navigate to login. Not a snackbar, as originally drafted here: the teardown pops
  to root, which destroys the `ScaffoldMessenger` a snackbar would attach to, so the
  acknowledgement would flash for a frame at best. Awaiting a dialog anchored to the
  still-live route guarantees the user saw it. Not `logout()` either — see
  `completeSelfDeletion()`, whose doc comment explains why a server round-trip fails
  on an account that no longer exists.

Nothing is added to `settings_tab.dart`, which is already 3,272 lines.

Other venue users in case M2 need no new code — the `employee_logout_signals` realtime
listener already handles logout and the "account deleted" dialog.

## Testing

**SQL**, alongside `backend/supabase/tests/rls_tenant_isolation_test.sql`:

- `delete_own_account_data` is not executable by the `authenticated` role
- an open shift blocks case E, M1, and M2
- M1 leaves the venue and its other members alive
- M2 cascades to venue data and employee accounts
- completed shifts survive with `opened_by_user_id` NULL
- a user who also belongs to a second venue keeps their auth account
- a blocked M2 attempt leaves the venue, its data, and every account intact

**Flutter widget tests**, matching the style in `test/widgets/`:

- the sheet renders both the `self` and `venue_cascade` variants
- a blocker hides the password field and shows the Bosnian instruction
- a wrong password shows an inline Bosnian error

## Documentation

- `backend/EDGE_FUNCTIONS.md` — the new function
- `backend/SCHEMA.md` — both RPCs and the deletion semantics
- `docs/POLITIKA-PRIVATNOSTI.md` — a deletion clause. App Store review checks that the
  privacy policy matches in-app behaviour.
