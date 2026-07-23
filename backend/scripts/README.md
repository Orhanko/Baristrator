# Backend Scripts

Helper scripts for managing the Baristrator backend.

## create-test-users.sh

Creates test users for development and outputs their UUIDs for use in `seed.sql`.

### Usage

```bash
cd backend
./scripts/create-test-users.sh
```

### What it does

1. Extracts the service role key from `supabase status`
2. Creates two test users:
   - **System Admin**: `admin@baristrator.com` / `admin123`
   - **Venue Owner**: `owner@coffeehouse.com` / `owner123`
3. Outputs the user UUIDs and SQL statements to add them to `seed.sql`

### After running

1. Copy the output SQL statements
2. Uncomment and update the relevant sections in `supabase/seed.sql`
3. Run `supabase db reset` to apply the changes

### Manual Alternative

If you prefer to create users manually:

1. Open Supabase Studio: http://127.0.0.1:54323
2. Go to **Authentication** → **Users** → **Add User**
3. Create users with email/password
4. Copy the user UUIDs
5. Update `supabase/seed.sql` with the UUIDs
6. Uncomment the `system_admins` and `memberships` INSERT statements
