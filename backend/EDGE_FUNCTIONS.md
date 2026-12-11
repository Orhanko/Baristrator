# Edge Functions Guide

## What are Edge Functions?

Edge Functions are serverless TypeScript/JavaScript functions that run on Supabase's infrastructure. They allow you to:

- Perform operations that require elevated privileges (like creating users)
- Execute backend logic without exposing sensitive keys
- Handle complex business logic server-side

## Available Functions

### 1. create-venue-manager

**Purpose**: Create a new manager user and assign them to a venue

**Security**: 
- Requires authentication
- Only system admins can call this function
- Uses service role key server-side (never exposed to client)

**Source**: [supabase/functions/create-venue-manager](./supabase/functions/create-venue-manager/)

### 2. delete-own-account

**Purpose**: Lets the signed-in user permanently delete their own account.
Required by App Store Review Guideline 5.1.1(v). Anyone with a valid session
can call it on themselves — there is no admin/role gate, because the account
holder is deleting their own data.

**Security**:
- Requires authentication; the caller's id comes from the verified JWT and is
  never taken from the request body.
- Re-verifies the caller's current password (via a disposable
  `signInWithPassword` client) before doing anything destructive.
- Refuses system administrators with `system_admin_forbidden` — they are not
  self-service creatable, and removing one could orphan the platform.
- All data deletion happens inside one Postgres transaction, in
  `delete_own_account_data()`, which is `service_role`-only and unreachable
  through PostgREST. See `backend/SCHEMA.md` for what that function does.

**Request**: `POST` with body `{ "password": "<current password>" }`.

**Response**:
- `200 { "success": true, "mode": "self" | "venue_cascade", "orphaned_auth_user_ids"?: string[] }`
  - `mode: "self"` — only the caller's own data was removed.
  - `mode: "venue_cascade"` — the caller was the last active manager of a
    venue, so the venue and everyone tied only to it were removed too.
  - `orphaned_auth_user_ids` is present only if deleting a swept-up member's
    `auth.users` row failed after the transaction had already committed (see
    Behaviour, step 6).
- Non-200 `{ "error", "code", "detail"? }`, where `code` is one of:
  - `missing_password` (400) — body was empty, unparsable, or had no string
    `password`.
  - `unauthorized` (401) — missing/invalid Authorization header.
  - `invalid_password` (401) — password did not match.
  - `system_admin_forbidden` (403) — caller is a system administrator.
  - `active_shift_own` (409) — caller has an open shift.
  - `active_shift_venue` (409) — caller is the last manager and some shift at
    the venue is open; `detail` names the shift holder.
  - `preview_failed` (400) — the advisory preview RPC errored.
  - `delete_failed` (400 or 500) — any other failure (Postgres error,
    memberships fetch, logout-signal insert, or an admin-API auth delete for
    the caller themselves).

**Behaviour**:
1. Verifies the JWT and looks up the user; rejects system administrators.
2. Re-verifies the password.
3. Calls `account_deletion_preview_for(p_user_id)` as an advisory pre-check,
   purely so other venue users are not warned/logged out for a deletion that
   was never going to succeed. Surfaces the same `active_shift_own` /
   `active_shift_venue` codes if it finds a blocker.
4. If the caller is the last manager of a venue (heading for
   `mode: "venue_cascade"`), fetches the venue's other members and inserts
   rows into `employee_logout_signals`, then waits 2 seconds so they are
   logged out before the venue disappears. This has to happen *before* the
   delete: `employee_logout_signals.venue_id` cascades from `venues`, so the
   insert cannot happen after, and it cannot run inside the deleting
   transaction because uncommitted rows are invisible to other clients.
5. Calls `delete_own_account_data(p_user_id)`, which re-checks every
   precondition inside its own transaction — closing the gap between step 3's
   advisory check and this call — and performs the deletion.
6. Deletes the returned `auth.users` rows through the admin API: every
   swept-up member first, the caller last, so a partial failure leaves the
   caller able to log in and retry rather than locked out of a half-deleted
   account. A swept member's deletion failing here is reported back in
   `orphaned_auth_user_ids` rather than silently dropped — their membership
   row is already gone, so nothing else would ever find them again.

Blocked while a shift is open: the caller's own shift for a plain deletion,
and any shift at the venue when the venue itself would be destroyed.

**Testing**: the repo has no Deno toolchain, so this function's only
executable coverage is `backend/scripts/smoke-delete-own-account.sh`:

```bash
# terminal 1 — serve the function (local stack must already be running)
cd backend && supabase functions serve delete-own-account --no-verify-jwt

# terminal 2 — run the smoke test
bash backend/scripts/smoke-delete-own-account.sh
```

It seeds its own venue/manager/employee fixtures through the admin and REST
APIs and cleans them up on exit; see the script's header comment for what
each case asserts.

**Maintainer note — `--no-verify-jwt` is a local-only workaround, not a
deployment setting.** `config.toml` has no `[functions.delete-own-account]`
block, so a deployed invocation defaults to `verify_jwt = true` — the JWT is
checked before the function runs, same as any other function. The
`--no-verify-jwt` flag above is needed only when *serving locally*: local
GoTrue signs user access tokens with ES256, while the CLI's local edge
runtime only verifies the legacy HS256 JWT secret, so without the flag it
answers every real user token with `{"msg":"Invalid JWT"}` before the
function is ever invoked. The function still checks the token itself, via
`auth.getUser(token)` against GoTrue, which does understand ES256 — that
check is what actually gates access, both locally and in production. Do
**not** "fix" the local mismatch by adding `verify_jwt = false` to
`config.toml`: that setting deploys, and would remove JWT verification from
the real, hosted function. This is not a live vulnerability today — nothing
sets it — but it is the mistake this note exists to prevent.

## Local Development

### Starting Edge Functions

To run Edge Functions locally, use:

```bash
cd backend
supabase functions serve <function-name> --no-verify-jwt
```

Example:
```bash
supabase functions serve create-venue-manager --no-verify-jwt
```

The function will be available at:
```
http://127.0.0.1:54321/functions/v1/<function-name>
```

### Stopping Edge Functions

Press `Ctrl+C` in the terminal where the function is running.

### Viewing Logs

Logs are displayed in real-time in the terminal where you started the function.

## Development Workflow

1. **Create Function**:
   ```bash
   supabase functions new my-function
   ```

2. **Edit Function**:
   Edit the file at `supabase/functions/my-function/index.ts`

3. **Serve Locally**:
   ```bash
   supabase functions serve my-function --no-verify-jwt
   ```

4. **Test**:
   Use curl or your Flutter app to test the function

5. **Deploy** (when ready for production):
   ```bash
   supabase functions deploy my-function
   ```

## Environment Variables

Edge Functions automatically have access to:

- `SUPABASE_URL`: Your Supabase project URL
- `SUPABASE_SERVICE_ROLE_KEY`: Admin key for elevated operations
- `SUPABASE_ANON_KEY`: Public key for client operations

## Best Practices

### 1. Always Validate Input

```typescript
const { email, password } = await req.json()

if (!email || !password) {
  return new Response(
    JSON.stringify({ error: 'Missing required fields' }),
    { status: 400 }
  )
}
```

### 2. Check Authorization

```typescript
// Verify user is authenticated
const { data: { user }, error } = await supabaseClient.auth.getUser()

if (error || !user) {
  return new Response(
    JSON.stringify({ error: 'Unauthorized' }),
    { status: 401 }
  )
}

// Check specific permissions
const { data: isAdmin } = await supabaseClient
  .from('system_admins')
  .select('user_id')
  .eq('user_id', user.id)
  .single()

if (!isAdmin) {
  return new Response(
    JSON.stringify({ error: 'Forbidden' }),
    { status: 403 }
  )
}
```

### 3. Handle CORS

```typescript
const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

// Handle preflight
if (req.method === 'OPTIONS') {
  return new Response('ok', { headers: corsHeaders })
}

// Include in all responses
return new Response(
  JSON.stringify({ data }),
  { headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
)
```

### 4. Use Try-Catch

```typescript
try {
  // Your logic here
} catch (error) {
  console.error('Error:', error)
  return new Response(
    JSON.stringify({ error: 'Internal server error' }),
    { status: 500, headers: corsHeaders }
  )
}
```

### 5. Use Admin Client for Privileged Operations

```typescript
// Admin client (has service role key)
const supabaseAdmin = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
)

// Regular client (uses user's auth token)
const supabaseClient = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_ANON_KEY') ?? '',
  {
    global: {
      headers: { Authorization: req.headers.get('Authorization')! },
    }
  }
)
```

## Debugging

### View Function Logs

Logs are printed to the terminal where you ran `supabase functions serve`.

Add debug logs:
```typescript
console.log('Debug info:', someVariable)
console.error('Error occurred:', error)
```

### Test with curl

```bash
curl -X POST "http://127.0.0.1:54321/functions/v1/my-function" \
  -H "Authorization: Bearer YOUR_ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"key": "value"}'
```

### Common Issues

**Issue**: "Function not found"
- **Solution**: Make sure the function is running (`supabase functions serve`)

**Issue**: "CORS error"
- **Solution**: Add CORS headers to all responses, including errors

**Issue**: "Unauthorized"
- **Solution**: Include the Authorization header with a valid access token

**Issue**: "Import error"
- **Solution**: Use full URLs for imports (e.g., `https://esm.sh/@supabase/supabase-js@2`)

## Deployment

### Prerequisites

1. Link to your Supabase project:
   ```bash
   supabase login
   supabase link --project-ref your-project-ref
   ```

### Deploy a Function

```bash
supabase functions deploy <function-name>
```

Example:
```bash
supabase functions deploy create-venue-manager
```

### Deploy All Functions

```bash
supabase functions deploy
```

### Verify Deployment

After deployment, your function will be available at:
```
https://your-project-ref.supabase.co/functions/v1/<function-name>
```

The Flutter app will automatically use this URL in production.

## Resources

- [Supabase Edge Functions Documentation](https://supabase.com/docs/guides/functions)
- [Deno Documentation](https://deno.land/manual)
- [TypeScript Documentation](https://www.typescriptlang.org/docs/)
