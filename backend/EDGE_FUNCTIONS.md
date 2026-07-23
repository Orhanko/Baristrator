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

**Usage**: See [MANAGER_CREATION.md](../MANAGER_CREATION.md)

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
