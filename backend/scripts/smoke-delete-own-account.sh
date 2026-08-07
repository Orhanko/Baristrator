#!/usr/bin/env bash
# =============================================================================
# Smoke test for the `delete-own-account` Edge Function
# =============================================================================
#
# This is the only executable coverage the function has: the repo has no Deno
# toolchain, so there are no unit tests. Everything the function delegates to
# (account_deletion_preview_for / delete_own_account_data) is covered by
# backend/supabase/tests/account_self_deletion_test.sql. What lives *only* here
# is the HTTP contract: the password re-check, the refusal paths, and the
# status codes plus machine `code` values the Flutter client maps to Bosnian
# text.
#
# HOW TO RUN
# ----------
#   Terminal 1 — serve the function (the local stack must already be up):
#       cd backend && supabase functions serve delete-own-account --no-verify-jwt
#
#   Terminal 2 — run this script:
#       bash backend/scripts/smoke-delete-own-account.sh
#
# --no-verify-jwt is required LOCALLY and skips nothing that matters. Local
# GoTrue signs user access tokens with ES256 (asymmetric JWT signing keys),
# while the CLI's edge runtime only verifies the legacy HS256 JWT secret, so it
# answers every real user token with {"msg":"Invalid JWT"} before the function
# is ever invoked. Hosted Supabase validates ES256 against JWKS and does not
# have this problem. The gate that actually matters is inside the function —
# auth.getUser(token), against GoTrue, which does understand ES256 — and that
# still runs. The script fails loudly if you forget the flag.
#
# The script reads API_URL / ANON_KEY / SERVICE_ROLE_KEY from `supabase status
# -o env` (nothing is hard-coded); export those variables yourself to point it
# somewhere else. It seeds its own fixtures through the admin + REST APIs and
# removes them again from an EXIT trap, so repeated runs stay idempotent. It
# also sweeps up leftovers from an earlier interrupted run before seeding.
#
# It ASSERTS: every case prints one PASS/FAIL line, and the script exits
# non-zero if any case failed.
#
# CASES
#   1. missing password                              -> 400 missing_password
#   2. wrong password                                -> 401 invalid_password
#   3. correct password, caller holds an open shift  -> 409 active_shift_own
#   4. correct password, shift closed                -> 200 mode=self
#   5. sole manager, employee's shift open           -> 409 active_shift_venue
#  5b. the RPC's raw P0001 shape, called directly    -> message=code, details=holder
#   6. sole manager, no shift open                   -> 200 mode=venue_cascade
#      (also proves the logout signal is committed before the venue cascade)
#
# FIXTURES
#   One venue, one manager, two employees. The brief calls for one employee;
#   a second is required because case 4 deletes the first employee's account
#   outright, and cases 5-6 still need a live employee to hold the shift that
#   blocks the manager and to be swept up by the venue cascade.
# =============================================================================

set -uo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

die() {
  printf "${RED}ERROR: %s${NC}\n" "$1" >&2
  exit 1
}

for cmd in curl jq; do
  command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is required but not installed."
done

# -----------------------------------------------------------------------------
# Configuration — read from `supabase status -o env`, never hard-coded.
# -----------------------------------------------------------------------------
if [ -z "${SERVICE_ROLE_KEY:-}" ] || [ -z "${ANON_KEY:-}" ] || [ -z "${API_URL:-}" ]; then
  printf "${BLUE}Reading local stack credentials from 'supabase status -o env'...${NC}\n"
  STATUS_ENV="$(cd "$BACKEND_DIR" && supabase status -o env 2>/dev/null)"
  [ -n "$STATUS_ENV" ] || die "'supabase status -o env' produced nothing. Is the local stack running?"

  read_status() { printf '%s\n' "$STATUS_ENV" | sed -n "s/^$1=\"\(.*\)\"\$/\1/p" | head -1; }

  API_URL="${API_URL:-$(read_status API_URL)}"
  ANON_KEY="${ANON_KEY:-$(read_status ANON_KEY)}"
  SERVICE_ROLE_KEY="${SERVICE_ROLE_KEY:-$(read_status SERVICE_ROLE_KEY)}"
fi

[ -n "${API_URL:-}" ]          || die "Could not determine API_URL."
[ -n "${ANON_KEY:-}" ]         || die "Could not determine ANON_KEY."
[ -n "${SERVICE_ROLE_KEY:-}" ] || die "Could not determine SERVICE_ROLE_KEY."

FN_URL="${API_URL}/functions/v1/delete-own-account"
REST_URL="${API_URL}/rest/v1"
ADMIN_URL="${API_URL}/auth/v1/admin"

PASSWORD='SmokeDoa!Passw0rd'
WRONG_PASSWORD='SmokeDoa!Wr0ngPass'
EMAIL_PREFIX='smoke-doa'
VENUE_PREFIX='SMOKE-DOA'
RUN_ID="$(date +%s)$$"

# -----------------------------------------------------------------------------
# HTTP helpers. Each sets HTTP_STATUS and HTTP_BODY.
# -----------------------------------------------------------------------------
SVC_HEADERS=(
  -H "apikey: ${SERVICE_ROLE_KEY}"
  -H "Authorization: Bearer ${SERVICE_ROLE_KEY}"
  -H "Content-Type: application/json"
)

svc() { # method url [json-body]
  local method="$1" url="$2" body="${3:-}" resp
  if [ -n "$body" ]; then
    resp="$(curl -sS -w $'\n%{http_code}' -X "$method" "$url" "${SVC_HEADERS[@]}" \
      -H 'Prefer: return=representation' -d "$body")"
  else
    resp="$(curl -sS -w $'\n%{http_code}' -X "$method" "$url" "${SVC_HEADERS[@]}")"
  fi
  HTTP_STATUS="${resp##*$'\n'}"
  HTTP_BODY="${resp%$'\n'*}"
}

call_function() { # access-token json-body
  local resp
  resp="$(curl -sS -w $'\n%{http_code}' -X POST "$FN_URL" \
    -H "apikey: ${ANON_KEY}" \
    -H "Authorization: Bearer $1" \
    -H 'Content-Type: application/json' \
    -d "$2")"
  HTTP_STATUS="${resp##*$'\n'}"
  HTTP_BODY="${resp%$'\n'*}"
}

# -----------------------------------------------------------------------------
# Assertions. Failures accumulate per case; case_result prints one line.
# -----------------------------------------------------------------------------
PASSED=0
FAILED=0
CASE_ERRORS=''

chk() { # actual expected label
  if [ "$1" != "$2" ]; then
    CASE_ERRORS="${CASE_ERRORS}        - ${3}: expected '${2}', got '${1}'"$'\n'
  fi
}

chk_contains() { # haystack needle label
  case "$1" in
    *"$2"*) ;;
    *) CASE_ERRORS="${CASE_ERRORS}        - ${3}: '${1}' does not contain '${2}'"$'\n' ;;
  esac
}

case_result() { # description
  if [ -z "$CASE_ERRORS" ]; then
    printf "${GREEN}PASS${NC}  %s\n" "$1"
    PASSED=$((PASSED + 1))
  else
    printf "${RED}FAIL${NC}  %s\n%s" "$1" "$CASE_ERRORS"
    FAILED=$((FAILED + 1))
  fi
  CASE_ERRORS=''
}

# -----------------------------------------------------------------------------
# Fixture management
# -----------------------------------------------------------------------------
CREATED_USER_IDS=()
CREATED_VENUE_IDS=()

purge_stale_fixtures() {
  # Venues first: memberships/shifts cascade from them.
  svc DELETE "${REST_URL}/venues?name=like.${VENUE_PREFIX}*"
  local users
  svc GET "${ADMIN_URL}/users?page=1&per_page=1000"
  users="$(printf '%s' "$HTTP_BODY" \
    | jq -r --arg p "$EMAIL_PREFIX" '.users[]? | select(.email | startswith($p)) | .id' 2>/dev/null)"
  local uid
  for uid in $users; do
    svc DELETE "${ADMIN_URL}/users/${uid}"
  done
}

cleanup() {
  local status=$?
  printf "\n${BLUE}Cleaning up fixtures...${NC}\n"
  local id
  for id in ${CREATED_VENUE_IDS[@]+"${CREATED_VENUE_IDS[@]}"}; do
    svc DELETE "${REST_URL}/venues?id=eq.${id}" >/dev/null 2>&1
  done
  for id in ${CREATED_USER_IDS[@]+"${CREATED_USER_IDS[@]}"}; do
    # 404 is expected for accounts the function under test already removed.
    svc DELETE "${ADMIN_URL}/users/${id}" >/dev/null 2>&1
  done
  exit $status
}

# These three set a global rather than echoing: they register cleanup state and
# call die() on failure, neither of which survives a $(...) subshell.
NEW_USER_ID=''
NEW_TOKEN=''
NEW_SHIFT_ID=''

create_user() { # email password full_name -> sets NEW_USER_ID
  svc POST "${ADMIN_URL}/users" "$(jq -nc \
    --arg e "$1" --arg p "$2" --arg n "$3" \
    '{email:$e, password:$p, email_confirm:true, user_metadata:{full_name:$n}}')"
  NEW_USER_ID="$(printf '%s' "$HTTP_BODY" | jq -r '.id // empty')"
  [ -n "$NEW_USER_ID" ] || die "Could not create user $1 (HTTP $HTTP_STATUS): $HTTP_BODY"
  CREATED_USER_IDS+=("$NEW_USER_ID")
}

sign_in() { # email password -> sets NEW_TOKEN
  local resp
  resp="$(curl -sS -X POST "${API_URL}/auth/v1/token?grant_type=password" \
    -H "apikey: ${ANON_KEY}" -H 'Content-Type: application/json' \
    -d "$(jq -nc --arg e "$1" --arg p "$2" '{email:$e, password:$p}')")"
  NEW_TOKEN="$(printf '%s' "$resp" | jq -r '.access_token // empty')"
  [ -n "$NEW_TOKEN" ] || die "Could not sign in as $1: $resp"
}

open_shift() { # venue_id user_id -> sets NEW_SHIFT_ID
  svc POST "${REST_URL}/shifts" "$(jq -nc --arg v "$1" --arg u "$2" \
    '{venue_id:$v, status:"in_progress", opened_by_user_id:$u, starting_money:100}')"
  NEW_SHIFT_ID="$(printf '%s' "$HTTP_BODY" | jq -r '.[0].id // empty')"
  [ -n "$NEW_SHIFT_ID" ] || die "Could not open shift (HTTP $HTTP_STATUS): $HTTP_BODY"
}

close_shift() { # shift_id
  svc PATCH "${REST_URL}/shifts?id=eq.$1" '{"status":"completed"}'
  [ "$HTTP_STATUS" = "200" ] || die "Could not close shift $1 (HTTP $HTTP_STATUS): $HTTP_BODY"
}

# Same reasoning as venue_exists: only 404 counts as "gone". Treating every
# non-200 as "gone" would let a 500 satisfy an assertion that the row was
# deleted.
auth_user_exists() { # user_id -> "yes" | "no" | "query-failed:<status>"
  svc GET "${ADMIN_URL}/users/$1"
  case "$HTTP_STATUS" in
    200) printf 'yes' ;;
    404) printf 'no' ;;
    *) printf 'query-failed:%s' "$HTTP_STATUS" ;;
  esac
}

# jq 'length' is not usable here: a PostgREST error body is a one-key object, so
# it also has length 1 and would read as "the venue is still there". Both of
# these gate on HTTP 200 first and then look at actual row contents, so a failed
# query reports a distinguishable value that fails the assertion rather than
# passing for the wrong reason.
venue_exists() { # venue_id -> "yes" | "no" | "query-failed:<status>"
  svc GET "${REST_URL}/venues?id=eq.$1&select=id"
  if [ "$HTTP_STATUS" != "200" ]; then
    printf 'query-failed:%s' "$HTTP_STATUS"
    return
  fi
  if [ -n "$(printf '%s' "$HTTP_BODY" | jq -r '.[0].id // empty')" ]; then
    printf 'yes'
  else
    printf 'no'
  fi
}

membership_count() { # venue_id -> echoes count | "query-failed:<status>"
  svc GET "${REST_URL}/memberships?venue_id=eq.$1&select=id"
  if [ "$HTTP_STATUS" != "200" ]; then
    printf 'query-failed:%s' "$HTTP_STATUS"
    return
  fi
  printf '%s' "$(printf '%s' "$HTTP_BODY" | jq -r '[.[] | .id] | length')"
}

body_field() { # jq-path
  printf '%s' "$HTTP_BODY" | jq -r "$1 // empty"
}

# -----------------------------------------------------------------------------
# Pre-flight
# -----------------------------------------------------------------------------
printf "${BLUE}=== delete-own-account smoke test ===${NC}\n"
printf "API:      %s\n" "$API_URL"
printf "Function: %s\n\n" "$FN_URL"

svc GET "${REST_URL}/venues?select=id&limit=1"
[ "$HTTP_STATUS" = "200" ] || die "REST API not reachable at ${REST_URL} (HTTP $HTTP_STATUS)."

# The function must be served. Anything other than "nothing listening" (000) or
# "no such route" (404) means the edge runtime has the function; whether the
# preflight itself is answered 200 or 401 depends on JWT verification settings.
PREFLIGHT_STATUS="$(curl -sS -o /dev/null -w '%{http_code}' -X OPTIONS "$FN_URL" 2>/dev/null)"
case "${PREFLIGHT_STATUS:-000}" in
  000|404)
    die "delete-own-account is not being served at ${FN_URL} (OPTIONS -> ${PREFLIGHT_STATUS:-no response}).
       Run 'cd backend && supabase functions serve delete-own-account' in another terminal."
    ;;
esac

printf "${YELLOW}Purging leftovers from any earlier run...${NC}\n"
purge_stale_fixtures
trap cleanup EXIT

# -----------------------------------------------------------------------------
# Seed: one venue, one manager, two employees
# -----------------------------------------------------------------------------
printf "${YELLOW}Seeding fixtures...${NC}\n"

MGR_EMAIL="${EMAIL_PREFIX}-mgr-${RUN_ID}@example.com"
EMP1_EMAIL="${EMAIL_PREFIX}-emp1-${RUN_ID}@example.com"
EMP2_EMAIL="${EMAIL_PREFIX}-emp2-${RUN_ID}@example.com"

MGR_NAME='Smoke Manager'
EMP1_NAME='Smoke Employee One'
EMP2_NAME='Smoke Employee Two'

svc POST "${REST_URL}/venues" "$(jq -nc --arg n "${VENUE_PREFIX} ${RUN_ID}" '{name:$n}')"
VENUE_ID="$(printf '%s' "$HTTP_BODY" | jq -r '.[0].id // empty')"
[ -n "$VENUE_ID" ] || die "Could not create venue (HTTP $HTTP_STATUS): $HTTP_BODY"
CREATED_VENUE_IDS+=("$VENUE_ID")

create_user "$MGR_EMAIL"  "$PASSWORD" "$MGR_NAME";  MGR_ID="$NEW_USER_ID"
create_user "$EMP1_EMAIL" "$PASSWORD" "$EMP1_NAME"; EMP1_ID="$NEW_USER_ID"
create_user "$EMP2_EMAIL" "$PASSWORD" "$EMP2_NAME"; EMP2_ID="$NEW_USER_ID"

svc POST "${REST_URL}/memberships" "$(jq -nc \
  --arg v "$VENUE_ID" \
  --arg m "$MGR_ID"  --arg mn "$MGR_NAME"  --arg me "$MGR_EMAIL" \
  --arg e1 "$EMP1_ID" --arg e1n "$EMP1_NAME" --arg e1e "$EMP1_EMAIL" \
  --arg e2 "$EMP2_ID" --arg e2n "$EMP2_NAME" --arg e2e "$EMP2_EMAIL" \
  '[{user_id:$m,  venue_id:$v, role:"manager",  active:true, full_name:$mn,  email:$me},
    {user_id:$e1, venue_id:$v, role:"employee", active:true, full_name:$e1n, email:$e1e},
    {user_id:$e2, venue_id:$v, role:"employee", active:true, full_name:$e2n, email:$e2e}]')"
[ "$HTTP_STATUS" = "201" ] || die "Could not create memberships (HTTP $HTTP_STATUS): $HTTP_BODY"

sign_in "$EMP1_EMAIL" "$PASSWORD"; EMP1_TOKEN="$NEW_TOKEN"
sign_in "$MGR_EMAIL"  "$PASSWORD"; MGR_TOKEN="$NEW_TOKEN"

printf "  venue    %s\n" "$VENUE_ID"
printf "  manager  %s\n" "$MGR_ID"
printf "  employee %s\n" "$EMP1_ID"
printf "  employee %s\n\n" "$EMP2_ID"

printf "${BLUE}--- cases ---${NC}\n"

# -----------------------------------------------------------------------------
# 1. Missing password -> 400 missing_password
# -----------------------------------------------------------------------------
call_function "$EMP1_TOKEN" '{}'

# This first call doubles as the check that the request actually reached the
# function rather than being turned away by the edge runtime's JWT gate.
if [ "$(printf '%s' "$HTTP_BODY" | jq -r '.msg // empty' 2>/dev/null)" = "Invalid JWT" ]; then
  die "The edge runtime rejected the user's access token before the function saw it.
       Re-serve with:  cd backend && supabase functions serve delete-own-account --no-verify-jwt
       (see the note at the top of this script — the function still verifies the JWT itself)."
fi

chk "$HTTP_STATUS" '400' 'status'
chk "$(body_field '.code')" 'missing_password' 'code'
case_result '1. missing password -> 400 missing_password'

# -----------------------------------------------------------------------------
# 2. Wrong password -> 401 invalid_password
#    The password re-check has no other coverage anywhere in the project.
# -----------------------------------------------------------------------------
call_function "$EMP1_TOKEN" "$(jq -nc --arg p "$WRONG_PASSWORD" '{password:$p}')"
chk "$HTTP_STATUS" '401' 'status'
chk "$(body_field '.code')" 'invalid_password' 'code'
chk "$(auth_user_exists "$EMP1_ID")" 'yes' 'caller account survives a wrong password'
case_result '2. wrong password -> 401 invalid_password'

# -----------------------------------------------------------------------------
# 3. Correct password while the caller holds an in_progress shift
#    -> 409 active_shift_own
# -----------------------------------------------------------------------------
open_shift "$VENUE_ID" "$EMP1_ID"; SHIFT_ID="$NEW_SHIFT_ID"
call_function "$EMP1_TOKEN" "$(jq -nc --arg p "$PASSWORD" '{password:$p}')"
chk "$HTTP_STATUS" '409' 'status'
chk "$(body_field '.code')" 'active_shift_own' 'code'
chk "$(auth_user_exists "$EMP1_ID")" 'yes' 'caller account survives the refusal'
case_result '3. own open shift -> 409 active_shift_own'

# -----------------------------------------------------------------------------
# 4. Correct password, shift closed -> 200 mode=self
# -----------------------------------------------------------------------------
close_shift "$SHIFT_ID"
call_function "$EMP1_TOKEN" "$(jq -nc --arg p "$PASSWORD" '{password:$p}')"
chk "$HTTP_STATUS" '200' 'status'
chk "$(body_field '.success')" 'true' 'success'
chk "$(body_field '.mode')" 'self' 'mode'
chk "$(auth_user_exists "$EMP1_ID")" 'no' "caller's auth.users row is gone"
chk "$(venue_exists "$VENUE_ID")" 'yes' 'venue survives'
chk "$(auth_user_exists "$MGR_ID")" 'yes' 'manager survives'
chk "$(auth_user_exists "$EMP2_ID")" 'yes' 'other employee survives'
chk "$(membership_count "$VENUE_ID")" '2' 'only the caller lost their membership'
case_result '4. shift closed -> 200 mode=self'

# -----------------------------------------------------------------------------
# 5. Sole manager with an employee's shift open -> 409 active_shift_venue,
#    detail naming the employee. The venue must survive.
# -----------------------------------------------------------------------------
open_shift "$VENUE_ID" "$EMP2_ID"; SHIFT2_ID="$NEW_SHIFT_ID"
call_function "$MGR_TOKEN" "$(jq -nc --arg p "$PASSWORD" '{password:$p}')"
chk "$HTTP_STATUS" '409' 'status'
chk "$(body_field '.code')" 'active_shift_venue' 'code'
chk_contains "$(body_field '.detail')" "$EMP2_NAME" 'detail names the shift holder'
chk "$(venue_exists "$VENUE_ID")" 'yes' 'venue survives the refusal'
chk "$(auth_user_exists "$MGR_ID")" 'yes' 'manager survives the refusal'
chk "$(auth_user_exists "$EMP2_ID")" 'yes' 'employee survives the refusal'
case_result '5. venue shift open -> 409 active_shift_venue'

# -----------------------------------------------------------------------------
# 5b. The RPC's own P0001 contract, called directly as service_role.
#
# Cases 3 and 5 are both stopped by the advisory preview gate, so the function's
# deleteError branch never runs in them -- yet that branch is what handles the
# TOCTOU window the whole design rests on (a shift opened between the preview
# and the RPC). It reads deleteError.message as the machine code and
# deleteError.details as the shift holder. Nothing else in the project checks
# that PostgREST actually surfaces RAISE ... USING DETAIL that way, so pin it
# here, against the same open shift case 5 just set up.
# -----------------------------------------------------------------------------
svc POST "${REST_URL}/rpc/delete_own_account_data" \
  "$(jq -nc --arg u "$MGR_ID" '{p_user_id:$u}')"
chk "$HTTP_STATUS" '400' 'status'
chk "$(body_field '.code')" 'P0001' 'pg error code'
chk "$(body_field '.message')" 'active_shift_venue' 'message carries the machine code'
chk "$(body_field '.details')" "$EMP2_NAME" 'details carries the shift holder'
chk "$(venue_exists "$VENUE_ID")" 'yes' 'the raised transaction rolled back'
case_result '5b. RPC raises P0001 with code in message, holder in details'

# -----------------------------------------------------------------------------
# 6. Sole manager, no shift open -> 200 mode=venue_cascade. The venue is gone
#    and the employee's auth.users row goes with it.
# -----------------------------------------------------------------------------
close_shift "$SHIFT2_ID"

# The logout signal has to be inserted AND committed before the venue goes.
# employee_logout_signals.venue_id cascades from venues, so an insert afterwards
# fails on a missing foreign key, and a row written inside the RPC's transaction
# is invisible to the very clients it is meant to warn. Poll from a second
# connection during the call: seeing the row proves it was committed while the
# venue was still alive, which is the whole point of the ordering.
SIGNAL_LOG="$(mktemp)"
(
  for _ in $(seq 1 60); do
    svc GET "${REST_URL}/employee_logout_signals?venue_id=eq.${VENUE_ID}&select=user_id"
    printf '%s' "$HTTP_BODY" | jq -r '.[]?.user_id // empty' >> "$SIGNAL_LOG" 2>/dev/null
    sleep 0.2
  done
) &
SIGNAL_POLLER_PID=$!

call_function "$MGR_TOKEN" "$(jq -nc --arg p "$PASSWORD" '{password:$p}')"

kill "$SIGNAL_POLLER_PID" >/dev/null 2>&1
wait "$SIGNAL_POLLER_PID" 2>/dev/null
SIGNALLED="$(sort -u "$SIGNAL_LOG" 2>/dev/null | grep -c "$EMP2_ID")"
rm -f "$SIGNAL_LOG"
chk "$SIGNALLED" '1' 'employee was signalled to log out before the venue cascade'

chk "$HTTP_STATUS" '200' 'status'
chk "$(body_field '.success')" 'true' 'success'
chk "$(body_field '.mode')" 'venue_cascade' 'mode'
chk "$(venue_exists "$VENUE_ID")" 'no' 'venue is gone'
chk "$(auth_user_exists "$MGR_ID")" 'no' "manager's auth.users row is gone"
chk "$(auth_user_exists "$EMP2_ID")" 'no' "employee's auth.users row is gone"
case_result '6. sole manager, no shift -> 200 mode=venue_cascade'

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
printf "\n${BLUE}--- summary ---${NC}\n"
printf "%d passed, %d failed, %d total\n" "$PASSED" "$FAILED" "$((PASSED + FAILED))"

if [ "$FAILED" -ne 0 ]; then
  printf "${RED}SMOKE TEST FAILED${NC}\n"
  exit 1
fi

printf "${GREEN}SMOKE TEST PASSED${NC}\n"
exit 0
