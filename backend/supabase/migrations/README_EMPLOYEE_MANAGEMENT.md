# Employee Management Migration

## Overview
This migration adds `employee_name` and `employee_email` columns to the `memberships` table to support the Employee Management feature.

## Why These Columns?
- Stores employee information directly in memberships table
- Avoids complex joins with `auth.users` table
- Improves query performance
- Simplifies data access in the Flutter app

## Migration File
`backend/supabase/migrations/20260218000000_add_employee_fields_to_memberships.sql`

## How to Apply (Local Supabase)

### Step 1: Reset Your Local Database
```bash
cd /Users/orhanpojskic/Desktop/baristrator/backend
supabase db reset
```

This will:
- Drop and recreate the database
- Run all migrations in order (including the new one)
- Apply the seed data

### Alternative: Apply Just This Migration
If you don't want to reset the entire database:

```bash
cd /Users/orhanpojskic/Desktop/baristrator/backend
supabase db push
```

This will apply only new migrations that haven't been run yet.

## What This Migration Does

1. **Adds `employee_name` column** (TEXT, nullable)
   - Stores the full name of the employee
   - Populated when creating new employees

2. **Adds `employee_email` column** (TEXT, nullable)
   - Stores the email address of the employee
   - Populated when creating new employees

3. **Creates index** on `employee_email`
   - Improves query performance for employee lookups

4. **Adds documentation** via SQL comments
   - Explains the purpose of each column

## Backward Compatibility

✅ **Safe to apply**
- Existing `memberships` records (managers) will have NULL values for these fields
- Only new employee records will populate these fields
- No data loss or breaking changes

## After Migration

Once applied, the Employee Management feature in the app will work correctly:
- ✅ Add employees with name and email
- ✅ View employee list with proper data
- ✅ Edit employee status (active/inactive)
- ✅ Delete employees

## Testing

After running the migration, verify in Supabase Studio:

```sql
-- Check that columns were added
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'memberships' 
AND column_name IN ('employee_name', 'employee_email');

-- Check the index was created
SELECT indexname 
FROM pg_indexes 
WHERE tablename = 'memberships' 
AND indexname = 'idx_memberships_employee_email';
```

## Rollback (If Needed)

If you need to rollback this migration:

```sql
-- Remove the columns
ALTER TABLE memberships DROP COLUMN IF EXISTS employee_name;
ALTER TABLE memberships DROP COLUMN IF EXISTS employee_email;

-- Remove the index
DROP INDEX IF EXISTS idx_memberships_employee_email;
```

⚠️ **Warning:** Only rollback if absolutely necessary, as you'll lose stored employee information.

## Next Steps

After applying this migration:

1. ✅ The Employee Management feature will work immediately
2. Test by adding an employee through the app
3. Verify the data appears in Supabase Studio
4. Consider implementing role-based access control for employees

---

**Migration Status:** Ready to apply  
**Breaking Changes:** None  
**Data Loss Risk:** None
