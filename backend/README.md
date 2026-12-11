# Baristrator Backend Setup Guide

This guide will help you set up a local Supabase instance for the Baristrator SaaS application.

## Prerequisites

- Docker Desktop installed and running
- [Supabase CLI](https://supabase.com/docs/guides/cli) (`brew install supabase/tap/supabase` on macOS)

The project is already initialised: `supabase/config.toml`, the migrations,
Edge Functions and pgTAP tests are all in this folder. Run every command below
from `backend/`.

## Step 1: Start the local Supabase stack

```bash
supabase start
```

This starts Postgres, Auth, Storage, Realtime and Studio in Docker. The first
run downloads the images and can take a few minutes. `supabase status` prints
the API URL (`http://127.0.0.1:54321`), the Studio URL
(`http://127.0.0.1:54323`) and the local keys.

## Step 2: Apply the migrations

```bash
supabase db reset
```

This rebuilds the database from `supabase/migrations/` and loads `supabase/seed.sql`.

## Step 3: Create a system admin

```bash
ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='choose-one' ./scripts/setup-admin-user.sh
```

Sign in to the app with that account, then create a venue and its manager from
the admin dashboard. Managers create their own employees from the app.

## Step 4: Serve the Edge Functions

```bash
supabase functions serve --no-verify-jwt
```

Creating and deleting users goes through these functions. See
[EDGE_FUNCTIONS.md](./EDGE_FUNCTIONS.md) for what each one does.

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
