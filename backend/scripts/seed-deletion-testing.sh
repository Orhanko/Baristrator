#!/usr/bin/env bash
#
# Seed the LOCAL Supabase stack with the accounts needed to walk through the
# account-self-deletion checklist in
# docs/superpowers/specs/2026-08-06-account-self-deletion-handoff.md
#
# Local only. It reads the service-role key from `supabase status` and refuses
# to run against anything that is not 127.0.0.1, because it creates users with
# known passwords and deletes any it finds from a previous run.
#
# Usage:
#   cd backend && bash scripts/seed-deletion-testing.sh
#
set -euo pipefail

SUPABASE_URL="${SUPABASE_URL:-http://127.0.0.1:54321}"

case "$SUPABASE_URL" in
  *127.0.0.1*|*localhost*) ;;
  *)
    echo "REFUSING: SUPABASE_URL is '$SUPABASE_URL', which is not local."
    echo "This script creates accounts with known passwords. Local only."
    exit 1
    ;;
esac

cd "$(dirname "$0")/.."

SERVICE_ROLE_KEY="${SUPABASE_SERVICE_ROLE_KEY:-$(supabase status -o env 2>/dev/null | grep '^SERVICE_ROLE_KEY=' | cut -d= -f2- | tr -d '"')}"
if [ -z "$SERVICE_ROLE_KEY" ]; then
  echo "Could not read the service-role key. Is the local stack running?"
  echo "Try: supabase start"
  exit 1
fi

DB_CONTAINER="${DB_CONTAINER:-supabase_db_backend}"
psql_do() { docker exec -i "$DB_CONTAINER" psql -U postgres -d postgres -qtA -c "$1"; }

PASSWORD="test1234"

VENUE_SURVIVES="11111111-0000-0000-0000-000000000001"
VENUE_CASCADE="11111111-0000-0000-0000-000000000002"

# --- clean up anything a previous run left behind -----------------------------
echo "Cleaning up previous seed…"
for email in mgr1@test.local mgr2@test.local emp@test.local solo@test.local emp2@test.local admin@test.local; do
  uid=$(psql_do "select id from auth.users where email = '$email'" || true)
  if [ -n "$uid" ]; then
    curl -s -X DELETE "$SUPABASE_URL/auth/v1/admin/users/$uid" \
      -H "apikey: $SERVICE_ROLE_KEY" -H "Authorization: Bearer $SERVICE_ROLE_KEY" >/dev/null
  fi
done
psql_do "delete from public.venues where id in ('$VENUE_SURVIVES','$VENUE_CASCADE')" >/dev/null

# --- create users -------------------------------------------------------------
# NOTE: must_change_password is deliberately NOT set. create-employee sets it,
# which would divert login into the forced-password-change screen and never
# reach the settings tab this checklist needs.
create_user() {
  local email=$1 name=$2
  local resp
  resp=$(curl -s -X POST "$SUPABASE_URL/auth/v1/admin/users" \
    -H "apikey: $SERVICE_ROLE_KEY" -H "Authorization: Bearer $SERVICE_ROLE_KEY" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"$email\",\"password\":\"$PASSWORD\",\"email_confirm\":true,\"user_metadata\":{\"full_name\":\"$name\"}}")
  local id
  id=$(printf '%s' "$resp" | sed -n 's/.*"id":"\([^"]*\)".*/\1/p' | head -1)
  if [ -z "$id" ]; then
    echo "Failed to create $email: $resp" >&2
    exit 1
  fi
  printf '%s' "$id"
}

echo "Creating users…"
MGR1=$(create_user mgr1@test.local "Amir Hodžić")
MGR2=$(create_user mgr2@test.local "Lejla Begić")
EMP=$(create_user  emp@test.local  "Amina Hasić")
SOLO=$(create_user solo@test.local "Tarik Zukić")
EMP2=$(create_user emp2@test.local "Nedim Softić")
ADMIN=$(create_user admin@test.local "System Administrator")

# System admin: belongs to no venue, sees the admin dashboard, and is the one
# account self-deletion refuses (system_admin_forbidden). That refusal branch
# has no automated coverage anywhere, so this is the only way to exercise it.
psql_do "
insert into public.system_admins (user_id, email, full_name)
values ('$ADMIN', 'admin@test.local', 'System Administrator');
" >/dev/null

# --- venues and memberships ---------------------------------------------------
echo "Creating venues and memberships…"
psql_do "
insert into public.venues (id, name, active) values
  ('$VENUE_SURVIVES', 'Kafe Preživjeli', true),
  ('$VENUE_CASCADE',  'Kafe Kaskada',    true);

insert into public.memberships (user_id, venue_id, role, active, full_name, email) values
  ('$MGR1', '$VENUE_SURVIVES', 'manager',  true, 'Amir Hodžić',  'mgr1@test.local'),
  ('$MGR2', '$VENUE_SURVIVES', 'manager',  true, 'Lejla Begić',  'mgr2@test.local'),
  ('$EMP',  '$VENUE_SURVIVES', 'employee', true, 'Amina Hasić',  'emp@test.local'),
  ('$SOLO', '$VENUE_CASCADE',  'manager',  true, 'Tarik Zukić',  'solo@test.local'),
  ('$EMP2', '$VENUE_CASCADE',  'employee', true, 'Nedim Softić', 'emp2@test.local');
" >/dev/null

cat <<EOF

Seeded. Password for every account: $PASSWORD

  Kafe Preživjeli  (survives — two managers, so nobody here is the last one)
    mgr1@test.local   manager   Amir Hodžić
    mgr2@test.local   manager   Lejla Begić
    emp@test.local    employee  Amina Hasić

  Kafe Kaskada  (cascades — solo@ is the ONLY manager)
    solo@test.local   manager   Tarik Zukić
    emp2@test.local   employee  Nedim Softić

  System admin (no venue — routes to the admin dashboard)
    admin@test.local  system admin

Checklist mapping:
  1. Employee, no open shift ......... emp@test.local     -> expect login screen after delete
  2. Employee with an open shift ..... emp@test.local     -> open a shift first, expect a blocker
  3. Sole manager cascade ............ solo@test.local    -> expect the venue named + 1 zaposlenik
                                       sign in emp2@ on a second device to see the logout dialog
  4. Wrong password .................. any of the above   -> expect "Lozinka nije tačna."
  5. System admin refusal ............ admin@test.local   -> the Edge Function must reject with
                                       system_admin_forbidden. This branch has NO automated
                                       coverage; a manual check is the only thing exercising it.

Run the app against local:
  cd app/baristrator && flutter run \\
    --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \\
    --dart-define=SUPABASE_ANON_KEY=\$(cd ../../backend && supabase status -o env | grep '^ANON_KEY=' | cut -d= -f2- | tr -d '"')

Re-run this script any time to reset these accounts.
EOF
