# Quick Start Guide

## 🚀 Get Up and Running in 5 Minutes

### Prerequisites Check
- ✅ Docker Desktop running
- ✅ Supabase CLI installed
- ✅ Flutter SDK installed

### Step 1: Start Backend (Terminal 1)

```bash
cd backend

# Start Supabase
supabase start

# Create system admin
./scripts/setup-admin-user.sh
```

**Expected output**: System admin created with email `orhan1pojskic@gmail.com`

### Step 2: Start Edge Functions (Terminal 2)

```bash
cd backend

# Start Edge Function for manager creation
supabase functions serve create-venue-manager --no-verify-jwt
```

**Expected output**: `Serving functions on http://127.0.0.1:54321/functions/v1/create-venue-manager`

### Step 3: Start Flutter App (Terminal 3)

```bash
cd app/baristrator

# Install dependencies (first time only)
flutter pub get

# Run the app
flutter run
```

**Expected output**: App launches on your device/simulator

### Step 4: Login

**Credentials**:
- Email: `orhan1pojskic@gmail.com`
- Password: `Orhan1423`

### Step 5: Create a Venue

1. Click **"Create Venue"** button
2. Fill in venue details
3. Click **"Create Venue"**

### Step 6: Add a Manager

1. Click on the venue you just created
2. Click **"Add Manager"** button
3. Fill in manager details:
   - Name: `John Doe`
   - Email: `john@example.com`
   - Password: `password123`
4. Click **"Add Manager"**

**Success!** The manager can now log in with their credentials.

---

## 📋 What You Can Do

### As System Admin
- ✅ Create venues (cafés/bars)
- ✅ View all venues
- ✅ Create managers for venues
- ✅ View venue details

### As Manager (Future)
- View assigned venue data
- Manage employees
- Track inventory
- Manage shifts

---

## 🛠️ Common Commands

### Backend

```bash
# Start Supabase
supabase start

# Stop Supabase
supabase stop

# Reset database (reapply migrations + seed)
supabase db reset

# Create system admin
./scripts/setup-admin-user.sh

# Start Edge Functions
supabase functions serve create-venue-manager --no-verify-jwt
```

### Flutter

```bash
# Install dependencies
flutter pub get

# Run app
flutter run

# Hot reload (in running app)
# Press 'r' in terminal

# Hot restart (in running app)
# Press 'R' in terminal

# Check for issues
flutter analyze
```

### Database

```bash
# Access database via Docker
docker exec -it supabase_db_backend psql -U postgres -d postgres

# View users
SELECT id, email FROM auth.users;

# View system admins
SELECT * FROM system_admins;

# View venues
SELECT id, name, city FROM venues;

# View memberships
SELECT u.email, v.name as venue, m.role 
FROM memberships m 
JOIN auth.users u ON u.id = m.user_id 
JOIN venues v ON v.id = m.venue_id;
```

---

## 🔧 Troubleshooting

### "Cannot connect to Docker daemon"
**Solution**: Start Docker Desktop

### "supabase: command not found"
**Solution**: Install Supabase CLI
```bash
brew install supabase/tap/supabase
```

### "Edge Function not found"
**Solution**: Make sure Edge Function is running in Terminal 2
```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

### "Login failed: Database error"
**Solution**: Reset database and recreate admin
```bash
cd backend
supabase db reset
./scripts/setup-admin-user.sh
```

### Flutter app won't connect
**Solution**: Check Supabase is running
```bash
cd backend
supabase status
```

---

## 📚 Documentation

- [README.md](./README.md) - Project overview
- [MANAGER_CREATION.md](./MANAGER_CREATION.md) - Manager creation guide
- [MANAGER_FEATURE_COMPLETE.md](./MANAGER_FEATURE_COMPLETE.md) - Feature summary
- [backend/README.md](./backend/README.md) - Backend setup
- [backend/SCHEMA.md](./backend/SCHEMA.md) - Database schema
- [backend/EDGE_FUNCTIONS.md](./backend/EDGE_FUNCTIONS.md) - Edge Functions guide

---

## 🎯 Current Features

### ✅ Implemented
- System admin authentication
- Venue management (create, view, list)
- Manager creation (secure Edge Function)
- Multi-tenant database with RLS
- BLoC state management in Flutter

### 🚧 Coming Soon
- Manager login and dashboard
- Employee management
- Inventory tracking
- Shift management
- Reports and analytics

---

## 💡 Tips

1. **Keep 3 terminals open**:
   - Terminal 1: Supabase backend
   - Terminal 2: Edge Functions
   - Terminal 3: Flutter app

2. **Hot reload is your friend**:
   - Press `r` in Flutter terminal after code changes
   - Much faster than full restart

3. **Check logs**:
   - Backend logs: Terminal 1
   - Edge Function logs: Terminal 2
   - Flutter logs: Terminal 3

4. **Database inspection**:
   - Use Supabase Studio: http://127.0.0.1:54323
   - Or use psql commands above

5. **Clean slate**:
   ```bash
   cd backend
   supabase db reset
   ./scripts/setup-admin-user.sh
   ```

---

**Need help?** Check the documentation files or review the logs in your terminals.
