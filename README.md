# Baristrator

A professional SaaS application for inventory and shift control management for cafés and bars.

## Project Structure

```
baristrator/
├── backend/          # Supabase backend (PostgreSQL + Auth + Storage)
│   ├── supabase/
│   │   ├── migrations/   # SQL migration files
│   │   └── seed.sql      # Seed data for development
│   ├── README.md         # Backend setup instructions
│   └── SCHEMA.md         # Database schema documentation
└── app/              # Flutter mobile application (to be implemented)
```

## Quick Start

### Prerequisites

- Docker Desktop installed and running
- Node.js 18+ installed
- Supabase CLI installed
- Flutter SDK installed (for mobile app)

### Backend Setup

1. Navigate to the backend directory:
   ```bash
   cd backend
   ```

2. Follow the setup instructions in [backend/README.md](./backend/README.md)

3. Initialize and start Supabase:
   ```bash
   supabase init
   supabase start
   ```

4. Apply migrations:
   ```bash
   supabase db reset
   ```

5. Create system admin user:
   ```bash
   ./scripts/setup-admin-user.sh
   ```

6. Start Edge Functions (in a separate terminal):
   ```bash
   supabase functions serve create-venue-manager --no-verify-jwt
   ```

### Flutter App Setup

1. Navigate to the app directory:
   ```bash
   cd app/baristrator
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Run the app:
   ```bash
   flutter run
   ```

4. Login with system admin credentials:
   - Email: `orhan1pojskic@gmail.com`
   - Password: `Orhan1423`

## Architecture

### Multi-Tenant SaaS Design

- **Tenant Isolation**: Each café/bar is a separate `venue` with complete data isolation
- **Row Level Security**: All tenant tables enforce strict access control via RLS policies
- **Scalable**: Designed to support thousands of venues with proper indexing

### Database Schema

See [backend/SCHEMA.md](./backend/SCHEMA.md) for complete schema documentation.

**Core Tables**:
- `venues` - Café/bar locations (tenants)
- `memberships` - User-venue relationships
- `employees` - Staff members
- `inventory_items` - Products and supplies
- `shifts` - Work shifts
- `shift_inventory_snapshots` - Inventory tracking per shift

### Access Control

- **System Admins**: Full access to all venues
- **Venue Members**: Access only to their venue's data

## Development Workflow

### Database Changes

1. **Never modify schema via Supabase Studio**
2. **Always create migration files**:
   ```bash
   supabase migration new descriptive_name
   ```
3. **Edit the migration file** in `supabase/migrations/`
4. **Apply migrations**:
   ```bash
   supabase db reset
   ```

### Testing

- Use seed data for development: `supabase db reset --seed`
- Create test venues and users via migrations or seed files
- Verify RLS policies by testing queries as different users

## Key Features

### Backend
- ✅ Multi-tenant architecture with complete data isolation
- ✅ Row Level Security (RLS) on all tenant tables
- ✅ UUID primary keys for distributed systems
- ✅ Comprehensive foreign key relationships
- ✅ Automatic timestamp management
- ✅ Production-ready indexing strategy
- ✅ Secure Edge Functions for privileged operations

### Flutter App
- ✅ System admin authentication
- ✅ Venue management (create, view, list)
- ✅ Manager creation with secure Edge Function
- ✅ BLoC state management pattern
- ✅ Modern Material Design UI

## Documentation

### Backend
- [Backend Setup Guide](./backend/README.md) - Step-by-step Supabase setup
- [Database Schema](./backend/SCHEMA.md) - Complete schema documentation
- [Edge Functions Guide](./backend/EDGE_FUNCTIONS.md) - Edge Functions documentation
- [Migration Files](./backend/supabase/migrations/) - SQL migration history

### Features
- [Manager Creation](./MANAGER_CREATION.md) - How to create venue managers
- [Setup Complete](./SETUP_COMPLETE.md) - Initial setup summary
- [Database Fix](./DATABASE_FIX.md) - Auth schema fix documentation

### Flutter App
- [App README](./app/baristrator/README.md) - Flutter app documentation

## License

[To be determined]
