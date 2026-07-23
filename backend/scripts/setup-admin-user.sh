#!/bin/bash

# Script to create the system admin user via Supabase Auth API
# This is safer than inserting directly into auth.users

set -e

echo "Creating system admin user..."

# Supabase connection details
SUPABASE_URL="http://127.0.0.1:54321"
SERVICE_ROLE_KEY="sb_secret_N7UND0UgjKTVK-Uodkm0Hg_xSvEMPvz"

# Admin user details
ADMIN_EMAIL="orhan1pojskic@gmail.com"
ADMIN_PASSWORD="Orhan1423"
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
echo "Login credentials:"
echo "  Email: ${ADMIN_EMAIL}"
echo "  Password: ${ADMIN_PASSWORD}"
echo ""
