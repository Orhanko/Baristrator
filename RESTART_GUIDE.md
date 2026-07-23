# Quick Start After Computer Restart

## Steps to Restart Your Project

### Terminal 1: Start Supabase Backend
```bash
cd backend
supabase start
./scripts/setup-admin-user.sh
```

### Terminal 2: Start Edge Functions
```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

### Terminal 3: Start Flutter App
```bash
cd app/baristrator
flutter run
```

## Login Credentials
- **Email**: `orhan1pojskic@gmail.com`
- **Password**: `Orhan1423`

## What Changed Today

### ✅ Venue Creation Simplified
- **Removed fields**: Email, Phone, Timezone
- **Kept fields**: Name (required), Address, City, Country

### ✅ Manager Creation Enhanced
- **Added field**: Phone Number (required)
- **Fields now**: Name, Email, Password, Phone Number

### ✅ New Feature: View Managers
- Click "View Managers" button in Venue Details
- See list of all managers for a venue
- Shows: Name, Email, Phone, Status, Date Added

## Testing the New Features

1. **Create a Venue** (no email/phone/timezone needed)
2. **Add a Manager** (phone number is now required)
3. **View Managers** (new button in Venue Details)

## If You Encounter Issues

### Reset Everything
```bash
cd backend
supabase db reset
./scripts/setup-admin-user.sh
```

### Check Status
```bash
cd backend
supabase status
```

### View Database
- Open Supabase Studio: http://127.0.0.1:54323
- Or use psql:
```bash
docker exec -it supabase_db_backend psql -U postgres -d postgres
```

## Files That Changed
- Database migration added
- Venue model updated (removed email, phone, timezone)
- Manager model created (new file)
- Create Venue screen simplified
- Add Manager screen enhanced (phone field)
- Managers List screen created (new file)
- Venue Details screen updated (View Managers button)
- Edge Function updated (stores phone, email in memberships)

See `VENUE_MANAGER_UPDATES.md` for complete details.
