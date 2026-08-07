# Baristrator Backend Setup Guide

This guide will help you set up a local Supabase instance for the Baristrator SaaS application.

## Prerequisites

- Docker Desktop installed and running
- Node.js 18+ installed
- npm or yarn package manager

## Step 1: Install Supabase CLI

```bash
npm install -g supabase
```

Or using Homebrew (macOS):
```bash
brew install supabase/tap/supabase
```

Verify installation:
```bash
supabase --version
```

## Step 2: Initialize Supabase Project

Navigate to the backend directory:
```bash
cd backend
```

Initialize Supabase:
```bash
supabase init
```

This creates the necessary configuration files and folder structure.

## Step 3: Start Local Supabase Stack

Start the local Supabase instance (this will use Docker):
```bash
supabase start
```

This command will:
- Pull required Docker images (if not already present)
- Start PostgreSQL database
- Start Supabase Studio (web UI)
- Start other Supabase services (Auth, Storage, etc.)

**First run may take 2-5 minutes** as it downloads Docker images.

## Step 4: Verify Installation

After `supabase start` completes, you should see output similar to:

```
Started supabase local development setup.

         API URL: http://localhost:54321
     GraphQL URL: http://localhost:54321/graphql/v1
          DB URL: postgresql://postgres:postgres@localhost:54322/postgres
      Studio URL: http://localhost:54323
    Inbucket URL: http://localhost:54324
      JWT secret: super-secret-jwt-token-with-at-least-32-characters-long
        anon key: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
service_role key: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

### Verify PostgreSQL is Running

```bash
supabase db ping
```

### Verify Studio is Accessible

Open your browser and navigate to:
```
http://localhost:54323
```

You should see the Supabase Studio interface.

## Step 5: Apply Database Migrations

Apply the initial migration:
```bash
supabase migration up
```

Or apply all pending migrations:
```bash
supabase db reset
```

## Step 6: Create Test Users (Optional)

To test authentication and RLS policies, create test users:

**Option 1: Use the helper script** (recommended):
```bash
./scripts/create-test-users.sh
```

This will create users and output their UUIDs. Copy the SQL statements and update `supabase/seed.sql`.

**Option 2: Manual creation**:
1. Open Supabase Studio: http://127.0.0.1:54323
2. Go to **Authentication** → **Users** → **Add User**
3. Create users with email/password
4. Copy the user UUIDs
5. Update `supabase/seed.sql` with the UUIDs
6. Uncomment the `system_admins` and `memberships` INSERT statements

## Step 7: Seed Test Data

Load seed data:
```bash
supabase db reset
```

This applies migrations and loads seed data automatically.

Or manually:
```bash
psql postgresql://postgres:postgres@localhost:54322/postgres -f supabase/seed.sql
```

## Useful Commands

### Stop Supabase
```bash
supabase stop
```

### View Logs
```bash
supabase logs
```

### Reset Database (applies all migrations + seed)
```bash
supabase db reset
```

### Run Database Tests (pgTAP)
```bash
supabase test db
```

⚠️ **`supabase test db` does NOT apply migrations.** It runs the pgTAP suite
against whatever is already loaded in the running database. If you have edited a
migration — changed a function body, added a column — and not reloaded it, the
suite tests the *old* code and reports green. A green suite that did not run the
code you changed is the most dangerous kind of green, because it reads as
confirmation.

After editing a migration, reload it before testing, either with a full

```bash
supabase db reset          # rebuilds from migrations + seed; DESTROYS local data
```

or, for a migration that is idempotent (`CREATE OR REPLACE` throughout), by
applying just that file in place — no data loss:

```bash
docker exec -i supabase_db_backend psql -U postgres -d postgres \
  -v ON_ERROR_STOP=1 < supabase/migrations/<file>.sql
```

### Create New Migration
```bash
supabase migration new migration_name
```

### Generate TypeScript Types
```bash
supabase gen types typescript --local > types/database.types.ts
```

## Database Connection Details

- **Host**: localhost
- **Port**: 54322
- **Database**: postgres
- **User**: postgres
- **Password**: postgres
- **Connection String**: `postgresql://postgres:postgres@localhost:54322/postgres`

## Important Notes

⚠️ **Never commit sensitive credentials** - The local setup uses default credentials suitable only for development.

⚠️ **All schema changes must be done via migrations** - Do not use Supabase Studio to modify the schema. Always create migration files.

## Troubleshooting

### Docker not running
Ensure Docker Desktop is running before executing `supabase start`.

### Port conflicts
If ports 54321-54324 are already in use, Supabase will attempt to find alternative ports. Check the output of `supabase start` for actual ports.

### Reset everything
```bash
supabase stop
supabase start
```

### View service status
```bash
supabase status
```
