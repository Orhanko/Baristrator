# Manager Creation Feature

## Overview

System admins can now create manager accounts for venues directly from the Flutter app. This feature uses a secure Supabase Edge Function to handle user creation with proper authentication.

## How It Works

### Architecture

```
Flutter App (System Admin)
    ↓
Edge Function (create-venue-manager)
    ↓
Supabase Auth Admin API (creates user)
    ↓
Database (creates membership record)
```

### Security

1. **Authentication Required**: Only authenticated users can call the Edge Function
2. **Authorization Check**: The function verifies the caller is a system admin
3. **Service Role Key**: User creation uses the secure service role key (server-side only)
4. **Venue Validation**: Ensures the venue exists before creating the manager
5. **Transactional**: If membership creation fails, the user is deleted (rollback)

## Usage

### From the Flutter App

1. **Log in as system admin**
2. **Navigate to Admin Dashboard**
3. **Click on a venue** to view details
4. **Click "Add Manager"**
5. **Fill in the form**:
   - Manager Name (e.g., "John Doe")
   - Email (e.g., "john@example.com")
   - Password (minimum 6 characters)
6. **Click "Add Manager"**

The manager account will be created and linked to the venue automatically.

### What Happens Behind the Scenes

1. **User Creation**: A new auth user is created with the provided email/password
2. **Email Confirmation**: The email is automatically confirmed (no verification needed)
3. **Membership Record**: A `memberships` record is created with:
   - `user_id`: The new user's ID
   - `venue_id`: The selected venue
   - `role`: 'manager'
   - `active`: true
   - `invited_by`: Your (system admin) user ID

## Edge Function Details

### Endpoint

```
POST http://127.0.0.1:54321/functions/v1/create-venue-manager
```

### Request Body

```json
{
  "email": "manager@example.com",
  "password": "securepassword",
  "full_name": "Manager Name",
  "venue_id": "uuid-of-venue"
}
```

### Response (Success)

```json
{
  "success": true,
  "user": {
    "id": "uuid-of-new-user",
    "email": "manager@example.com",
    "full_name": "Manager Name"
  },
  "message": "Manager created successfully"
}
```

### Response (Error)

```json
{
  "error": "Error message here"
}
```

### Status Codes

- `200`: Success
- `400`: Bad request (missing fields, invalid data)
- `401`: Unauthorized (not authenticated)
- `403`: Forbidden (not a system admin)
- `404`: Venue not found
- `500`: Internal server error

## Running Locally

### Start the Edge Function

The Edge Function is currently running in the background. To start it manually:

```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

This will serve the function at:
```
http://127.0.0.1:54321/functions/v1/create-venue-manager
```

### Stop the Edge Function

Press `Ctrl+C` in the terminal where the function is running.

## Testing

### Manual Test with curl

```bash
# First, get your access token by logging in
ACCESS_TOKEN="your-access-token-here"

# Create a manager
curl -X POST "http://127.0.0.1:54321/functions/v1/create-venue-manager" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "testmanager@example.com",
    "password": "password123",
    "full_name": "Test Manager",
    "venue_id": "your-venue-id-here"
  }'
```

### From Flutter App

1. Hot reload the app: `r` in the Flutter terminal
2. Log in as system admin
3. Navigate to a venue
4. Click "Add Manager"
5. Fill in the form and submit

## Database Changes

After creating a manager, you can verify in the database:

```sql
-- Check the new user exists
SELECT id, email, raw_user_metadata->>'full_name' as name
FROM auth.users
WHERE email = 'manager@example.com';

-- Check the membership was created
SELECT m.user_id, m.venue_id, m.role, v.name as venue_name
FROM memberships m
JOIN venues v ON v.id = m.venue_id
WHERE m.user_id = 'user-id-here';
```

## Files Modified

1. **`/backend/supabase/functions/create-venue-manager/index.ts`**
   - New Edge Function for secure manager creation

2. **`/app/baristrator/lib/services/admin_service.dart`**
   - Added `createManagerForVenue()` method

3. **`/app/baristrator/lib/screens/add_manager_screen.dart`**
   - Updated to call the new service method
   - Added proper error handling
   - Updated UI messaging

## Troubleshooting

### Edge Function Not Running

**Error**: "Failed to create manager: FunctionsHttpError"

**Solution**: Make sure the Edge Function is running:
```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

### "Forbidden: System admin privileges required"

**Error**: 403 status code

**Solution**: Make sure you're logged in as a system admin. Check:
```sql
SELECT * FROM system_admins WHERE user_id = 'your-user-id';
```

### "Venue not found"

**Error**: 404 status code

**Solution**: Make sure the venue ID is correct. Check:
```sql
SELECT id, name FROM venues;
```

### User Already Exists

**Error**: "Failed to create user: User already registered"

**Solution**: The email is already taken. Use a different email address.

## Production Deployment

For production, you'll need to:

1. **Deploy the Edge Function**:
   ```bash
   supabase login
   supabase link --project-ref your-project-ref
   supabase functions deploy create-venue-manager
   ```

2. **Update Flutter App**: The function URL will automatically use the production endpoint when deployed.

3. **Environment Variables**: The Edge Function automatically uses:
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_ROLE_KEY`
   - `SUPABASE_ANON_KEY`

## Next Steps

- [ ] Add email notifications to new managers
- [ ] Add ability to set custom roles (not just 'manager')
- [ ] Add ability to invite managers (send invite link instead of creating immediately)
- [ ] Add manager list view for each venue
- [ ] Add ability to deactivate/remove managers
