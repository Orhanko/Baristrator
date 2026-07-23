# Employee Creation Fix - Summary

## Problem
The employee creation in `settings_tab.dart` was using `auth.signUp()` directly, which caused the same issue as manager creation:

1. Manager calls `signUp()` to create employee
2. Session switches to the new employee (loses manager privileges)
3. Membership insert fails due to RLS policies

## Solution
Created an Edge Function `create-employee` that:
- Uses service role key with admin privileges
- Creates auth user WITHOUT switching sessions
- Inserts membership record with proper role
- Handles errors and rollback if needed

## Changes Made

### 1. Created Edge Function
**File:** `backend/supabase/functions/create-employee/index.ts`
- Uses Supabase Admin API to create users
- Creates employee membership record
- Includes error handling and cleanup

### 2. Updated Flutter Code
**File:** `app/baristrator/lib/screens/manager/tabs/settings_tab.dart`
- Changed `_addEmployee()` method to call Edge Function instead of `auth.signUp()`
- Removed direct membership insert
- Uses `supabase.functions.invoke('create-employee', ...)`

### 3. Documentation
**File:** `backend/supabase/functions/README.md`
- Documented both Edge Functions
- Included request/response examples
- Explained why Edge Functions are needed

## Testing

### Running Edge Functions
The functions are currently running locally at:
- `http://127.0.0.1:54321/functions/v1/create-venue-manager`
- `http://127.0.0.1:54321/functions/v1/create-employee`

### To Test Employee Creation:
1. Hot reload/restart your Flutter app
2. Login as system admin or manager
3. Navigate to Settings → Employee Management
4. Click "Add Employee"
5. Fill in the form and submit
6. Employee should be created successfully without session issues

## Production Deployment

When ready to deploy to production:

```bash
cd backend
supabase functions deploy create-venue-manager
supabase functions deploy create-employee
```

## Benefits

✅ No session switching issues
✅ Proper privilege management
✅ Transactional (rollback on error)
✅ Secure (service role key stays on server)
✅ Consistent approach for both managers and employees
