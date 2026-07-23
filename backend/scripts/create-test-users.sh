#!/bin/bash

# Script to create test users for development seeding
# This creates users via Supabase Auth API and outputs their UUIDs

set -e

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BLUE}Creating test users for Baristrator...${NC}\n"

# Get Supabase service role key (for admin operations)
# Try to extract from supabase status, or use environment variable
if [ -z "$SUPABASE_SERVICE_ROLE_KEY" ]; then
  echo -e "${YELLOW}Extracting service role key from supabase status...${NC}"
  SERVICE_ROLE_KEY=$(cd "$(dirname "$0")/.." && supabase status 2>/dev/null | grep -A 1 "Secret" | tail -1 | awk '{print $3}' || echo "")
  
  if [ -z "$SERVICE_ROLE_KEY" ]; then
    echo -e "${RED}Error: Could not extract service role key.${NC}"
    echo "Please run: cd backend && supabase status"
    echo "Then set SUPABASE_SERVICE_ROLE_KEY environment variable, or update this script."
    exit 1
  fi
else
  SERVICE_ROLE_KEY="$SUPABASE_SERVICE_ROLE_KEY"
fi

SUPABASE_URL="${SUPABASE_URL:-http://127.0.0.1:54321}"

# Function to create a user
create_user() {
  local email=$1
  local password=$2
  local name=$3
  
  echo -e "${YELLOW}Creating user: ${email}${NC}"
  
  response=$(curl -s -X POST "${SUPABASE_URL}/auth/v1/admin/users" \
    -H "apikey: ${SERVICE_ROLE_KEY}" \
    -H "Authorization: Bearer ${SERVICE_ROLE_KEY}" \
    -H "Content-Type: application/json" \
    -d "{
      \"email\": \"${email}\",
      \"password\": \"${password}\",
      \"email_confirm\": true,
      \"user_metadata\": {
        \"full_name\": \"${name}\"
      }
    }")
  
  user_id=$(echo $response | grep -o '"id":"[^"]*' | cut -d'"' -f4)
  
  if [ -z "$user_id" ]; then
    echo -e "${RED}Failed to create user: ${email}${NC}"
    echo "Response: $response"
    return 1
  fi
  
  echo -e "${GREEN}✓ Created user: ${email}${NC}"
  echo -e "  User ID: ${user_id}\n"
  echo "$user_id"
}

# Create system admin user
echo -e "${BLUE}=== Creating System Admin ===${NC}"
ADMIN_ID=$(create_user "admin@baristrator.com" "admin123" "System Administrator")

# Create venue member user
echo -e "${BLUE}=== Creating Venue Owner ===${NC}"
OWNER_ID=$(create_user "owner@coffeehouse.com" "owner123" "Venue Owner")

echo -e "\n${GREEN}=== User IDs for seed.sql ===${NC}"
echo -e "System Admin ID: ${ADMIN_ID}"
echo -e "Venue Owner ID: ${OWNER_ID}"
echo ""
echo -e "${YELLOW}Update your seed.sql file with these UUIDs:${NC}"
echo ""
echo "-- System Admin:"
echo "INSERT INTO system_admins (user_id, email, full_name)"
echo "VALUES ('${ADMIN_ID}', 'admin@baristrator.com', 'System Administrator');"
echo ""
echo "-- Venue Membership:"
echo "INSERT INTO memberships (user_id, venue_id, role, active)"
echo "VALUES ('${OWNER_ID}', '00000000-0000-0000-0000-000000000001', 'owner', true);"
echo ""
