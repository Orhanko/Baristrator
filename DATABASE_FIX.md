# Database Authentication Fix

## Problem

The Flutter app was showing this error when trying to log in:

```
AuthRetryableFetchException: Database error querying schema (status code: 500)
```

## Root Cause

The `seed.sql` file was attempting to insert directly into the `auth.users` table, which caused schema integrity issues. The `auth` schema in Supabase has strict requirements and should only be modified through the Auth API, not via direct SQL inserts.

## Solution

### 1. Removed Direct SQL Inserts

Updated `/backend/supabase/seed.sql` to remove the problematic `DO` block that was inserting into `auth.users`.

### 2. Created Setup Script

Created `/backend/scripts/setup-admin-user.sh` that:
- Uses the Supabase Auth Admin API to create users properly
- Handles idempotency (won't fail if user already exists)
- Inserts into `system_admins` table via Docker exec
- Works reliably with Supabase's auth system

### 3. New Workflow

After running `supabase db reset`, you must run:

```bash
cd backend
./scripts/setup-admin-user.sh
```

This creates the system admin user with proper authentication.

## Current Status

✅ Database reset successfully  
✅ Auth schema is intact  
✅ System admin user created:
- **Email**: `orhan1pojskic@gmail.com`
- **Password**: `Orhan1423`
- **User ID**: `a655488c-e458-450f-b780-90c8b21ea90a`

✅ Login tested via API - **WORKING**

## Next Steps

1. **Hot reload your Flutter app** (press `r` in the terminal)
2. **Try logging in** with the credentials above
3. The app should now successfully authenticate and show the admin dashboard

## Technical Details

### Why Direct SQL Inserts Failed

The `auth.users` table has:
- Complex triggers and constraints
- Encrypted password requirements
- Session management dependencies
- Identity linking requirements

Bypassing the Auth API breaks these mechanisms.

### Why the Script Works

The script uses:
1. **Auth Admin API** (`/auth/v1/admin/users`) to create users with proper:
   - Password hashing (bcrypt)
   - Email confirmation
   - Identity creation
   - Session management setup

2. **Docker exec** to insert into `system_admins` table:
   - Direct database access for application tables
   - Proper foreign key to `auth.users.id`
   - Idempotent with `ON CONFLICT DO UPDATE`

## Files Modified

- `/backend/supabase/seed.sql` - Removed direct auth.users insert
- `/backend/scripts/setup-admin-user.sh` - New setup script
- All Flutter files remain unchanged and working

## Testing

Login was verified to work via curl:

```bash
curl -X POST "http://127.0.0.1:54321/auth/v1/token?grant_type=password" \
  -H "apikey: sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH" \
  -H "Content-Type: application/json" \
  -d '{"email":"orhan1pojskic@gmail.com","password":"Orhan1423"}'
```

Response: ✅ Access token and user data returned successfully
