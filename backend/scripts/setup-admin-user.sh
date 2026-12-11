#!/bin/bash

# Script to create the system admin user via Supabase Auth API
# This is safer than inserting directly into auth.users

set -e

echo "Creating system admin user..."

# Supabase connection details
SUPABASE_URL="http://127.0.0.1:54321"
SERVICE_ROLE_KEY="${SUPABASE_SERVICE_ROLE_KEY:-$(cd "$(dirname "$0")/.." && supabase status -o env 2>/dev/null | grep '^SERVICE_ROLE_KEY=' | cut -d= -f2- | tr -d '"')}"
if [ -z "$SERVICE_ROLE_KEY" ]; then
  echo "Could not read the service-role key. Is the local stack running?"
  echo "Try: supabase start"
  exit 1
fi

# Admin user details: pass your own, e.g.
#   ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='...' ./scripts/setup-admin-user.sh
ADMIN_EMAIL="${ADMIN_EMAIL:?Set ADMIN_EMAIL to the admin login email}"
ADMIN_PASSWORD="${ADMIN_PASSWORD:?Set ADMIN_PASSWORD to the admin login password}"
ADMIN_NAME="System Administrator"

# Check if user already exists
echo "Checking if user exists..."
existing_user=$(curl -s "${SUPABASE_URL}/auth/v1/admin/users?email=${ADMIN_EMAIL}" \
  -H "apikey: ${SERVICE_ROLE_KEY}" \
  -H "Authorization: Bearer ${SERVICE_ROLE_KEY}")

user_id=$(echo "$existing_user" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4)

if [ -n "$user_id" ]; then
  echo "✓ User already exists with ID: $user_id"
else
  # Create user via Auth Admin API
  echo "Creating auth user..."
  response=$(curl -s -X POST "${SUPABASE_URL}/auth/v1/admin/users" \
    -H "apikey: ${SERVICE_ROLE_KEY}" \
    -H "Authorization: Bearer ${SERVICE_ROLE_KEY}" \
    -H "Content-Type: application/json" \
    -d "{
      \"email\": \"${ADMIN_EMAIL}\",
      \"password\": \"${ADMIN_PASSWORD}\",
      \"email_confirm\": true,
      \"user_metadata\": {
        \"full_name\": \"${ADMIN_NAME}\"
      }
    }")

  # Extract user ID (first "id" in response is the user id)
  user_id=$(echo "$response" | grep -o '"id":"[^"]*' | head -1 | cut -d'"' -f4 | tr -d '\n')

  if [ -z "$user_id" ]; then
    echo "Error creating user. Response:"
    echo "$response"
    exit 1
  fi

  echo "✓ User created with ID: $user_id"
fi

# Insert into system_admins table using Docker
echo "Adding to system_admins table..."
docker exec supabase_db_backend psql -U postgres -d postgres -c "
  INSERT INTO system_admins (user_id, email, full_name)
  VALUES ('${user_id}', '${ADMIN_EMAIL}', '${ADMIN_NAME}')
  ON CONFLICT (user_id) DO UPDATE
  SET email = EXCLUDED.email, full_name = EXCLUDED.full_name, updated_at = now();
"

echo ""
echo "✓ System admin user created successfully!"
echo ""
echo "Sign in as ${ADMIN_EMAIL} with the ADMIN_PASSWORD you passed."
echo ""
