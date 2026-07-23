# Venue and Manager Management Updates

## Summary of Changes

This update modifies the venue and manager creation logic to improve data organization and add manager listing functionality.

### Changes Made

#### 1. Database Schema Changes
- **Removed from `venues` table**: `email`, `phone` columns (not needed at venue level)
- **Made optional in `venues` table**: `timezone` (nullable with NULL default)
- **Added to `memberships` table**: 
  - `phone` (text) - Manager's phone number
  - `full_name` (text) - Manager's full name
  - `email` (text) - Manager's email (for easy display without querying auth.users)

#### 2. Flutter App Changes

**Models:**
- Updated `Venue` model - removed `email`, `phone`, `timezone` fields
- Created new `Manager` model for displaying manager information

**Services:**
- Updated `AdminService.createVenue()` - removed email, phone, timezone parameters
- Updated `AdminService.createManagerForVenue()` - added optional `phone` parameter
- Added `AdminService.getVenueManagers()` - fetches managers for a specific venue

**Screens:**
- **Create Venue Screen**: Removed email, phone, and timezone input fields
- **Add Manager Screen**: Added required phone number field
- **New Managers List Screen**: Displays all managers for a venue with email, phone, and status
- **Venue Details Screen**: Added "View Managers" button alongside "Add Manager"

**State Management:**
- Updated `VenueCubit.createVenue()` - removed email, phone, timezone parameters

#### 3. Backend Changes
- **Edge Function** (`create-venue-manager`): Updated to store phone, full_name, and email in memberships table
- **Migration** (`20260215142831_update_venue_and_membership_schema.sql`): Schema changes for venues and memberships tables

## How to Apply Changes

### Step 1: Reset the Database with New Migration

```bash
cd backend

# Stop Supabase if running
supabase stop

# Start Supabase and apply migrations
supabase start

# This will automatically apply the new migration
```

If you have existing data and want to preserve it:

```bash
cd backend
supabase db reset
```

### Step 2: Recreate System Admin User

```bash
cd backend
./scripts/setup-admin-user.sh
```

### Step 3: Restart Edge Functions

```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

### Step 4: Run Flutter App

```bash
cd app/baristrator

# Get dependencies if needed
flutter pub get

# Run the app
flutter run
```

## New Features

### 1. Simplified Venue Creation
- Only requires: Name, Address (optional), City (optional), Country (optional)
- No more email, phone, or timezone fields
- Cleaner, faster venue setup

### 2. Enhanced Manager Creation
- Now requires: Name, Email, Password, **Phone Number**
- Phone number is stored in the membership record
- Email is stored for easy retrieval

### 3. Managers List View
- New screen accessible from Venue Details
- Shows all managers for a venue
- Displays:
  - Manager name and avatar
  - Email address
  - Phone number
  - Active/Inactive status
  - Date added
- Pull to refresh functionality
- Empty state when no managers exist

## User Flow

### Creating a Venue
1. System Admin clicks "Create Venue"
2. Fills in: Name (required), Address, City, Country
3. Clicks "Create Venue"
4. Optionally adds a manager immediately

### Adding a Manager
1. System Admin goes to Venue Details
2. Clicks "Add Manager"
3. Fills in: Name, Email, Password, Phone Number (all required)
4. Clicks "Add Manager"
5. Manager account is created and linked to venue

### Viewing Managers
1. System Admin goes to Venue Details
2. Clicks "View Managers"
3. Sees list of all managers for that venue
4. Can pull to refresh the list

## Database Migration Details

The migration file: `backend/supabase/migrations/20260215142831_update_venue_and_membership_schema.sql`

Changes:
```sql
-- Remove from venues
ALTER TABLE venues DROP COLUMN IF EXISTS email;
ALTER TABLE venues DROP COLUMN IF EXISTS phone;
ALTER TABLE venues ALTER COLUMN timezone DROP NOT NULL;
ALTER TABLE venues ALTER COLUMN timezone SET DEFAULT NULL;

-- Add to memberships
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS phone text;
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS full_name text;
ALTER TABLE memberships ADD COLUMN IF NOT EXISTS email text;
```

## Files Modified

### Backend
- `backend/supabase/migrations/20260215142831_update_venue_and_membership_schema.sql` (new)
- `backend/supabase/functions/create-venue-manager/index.ts`

### Flutter App
- `app/baristrator/lib/models/venue.dart`
- `app/baristrator/lib/models/manager.dart` (new)
- `app/baristrator/lib/services/admin_service.dart`
- `app/baristrator/lib/screens/create_venue_screen.dart`
- `app/baristrator/lib/screens/add_manager_screen.dart`
- `app/baristrator/lib/screens/venue_details_screen.dart`
- `app/baristrator/lib/screens/managers_list_screen.dart` (new)
- `app/baristrator/lib/bloc/venue/venue_cubit.dart`

## Testing Checklist

- [ ] Start Supabase backend
- [ ] Migration applies without errors
- [ ] System admin user created successfully
- [ ] Edge Function starts without errors
- [ ] Flutter app compiles without errors
- [ ] Can create a venue (without email/phone/timezone fields)
- [ ] Can add a manager to a venue (with phone number)
- [ ] Can view managers list for a venue
- [ ] Manager information displays correctly (name, email, phone, status)
- [ ] Created manager can log in successfully

## Notes

- Existing venues will have NULL for timezone after migration
- Existing memberships will have NULL for phone, full_name, and email
- Only newly created managers will have complete information in memberships table
- The phone field is required when creating new managers
- The managers list shows all managers with 'manager' role for the selected venue
