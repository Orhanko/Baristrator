# Edge Functions

This directory contains Supabase Edge Functions for secure server-side operations.

## Available Functions

### 1. create-venue-manager
Creates a manager account and assigns them to a venue.

**Endpoint:** `http://127.0.0.1:54321/functions/v1/create-venue-manager`

**Authorization:** Requires manager authentication for the venue or system admin

**Request Body:**
```json
{
  "email": "manager@example.com",
  "password": "securepassword",
  "full_name": "Manager Name",
  "venue_id": "uuid-of-venue",
  "phone": "+1234567890"
}
```

**Response:**
```json
{
  "user_id": "uuid",
  "email": "manager@example.com",
  "full_name": "Manager Name",
  "venue_id": "uuid-of-venue"
}
```

### 2. create-employee
Creates an employee account and assigns them to a venue.

**Endpoint:** `http://127.0.0.1:54321/functions/v1/create-employee`

**Authorization:** Requires manager authentication for the venue

**Request Body:**
```json
{
  "email": "employee@example.com",
  "password": "securepassword",
  "full_name": "Employee Name",
  "venue_id": "uuid-of-venue"
}
```

**Response:**
```json
{
  "user_id": "uuid",
  "email": "employee@example.com",
  "full_name": "Employee Name",
  "venue_id": "uuid-of-venue"
}
```

### 3. logout-employee
Signals a specific employee to log out by inserting into `employee_logout_signals`. The employee's app receives the Realtime INSERT and shows "Vaš korisnički račun je obrisan" and logs out. Called **before** delete-employee, with a 1–2 second delay in between.

**Request Body:** `{ "user_id": "uuid", "venue_id": "uuid" }`

### 4. delete-employee
Deletes an employee account (membership + auth user) for a specific venue. Call after logout-employee + delay.

**Endpoint:** `http://127.0.0.1:54321/functions/v1/delete-employee`

**Authorization:** Requires manager authentication for the venue or system admin

**Request Body:**
```json
{
  "user_id": "uuid-of-employee-user",
  "venue_id": "uuid-of-venue",
  "membership_id": "optional-membership-id"
}
```

**Response (success):**
```json
{
  "success": true,
  "user_id": "uuid-of-employee-user",
  "venue_id": "uuid-of-venue"
}
```

### 5. logout-manager
Signals a specific manager to log out by inserting into `employee_logout_signals` (same table used for employees). The manager's app receives the Realtime INSERT and shows "Vaš korisnički račun je obrisan" and logs out. Called **before** delete-manager, with a 1–2 second delay in between.

**Endpoint:** `http://127.0.0.1:54321/functions/v1/logout-manager`

**Authorization:** Requires manager authentication for the venue or system admin

**Request Body:** `{ "user_id": "uuid", "venue_id": "uuid" }`

### 6. delete-manager
Deletes a manager account (membership + auth user) for a specific venue. Call after logout-manager + delay.

**Endpoint:** `http://127.0.0.1:54321/functions/v1/delete-manager`

**Authorization:** Requires manager authentication for the venue or system admin

**Restrictions (venue managers):** Cannot delete themselves; cannot delete the only remaining manager.

**Request Body:**
```json
{
  "user_id": "uuid-of-manager-user",
  "venue_id": "uuid-of-venue",
  "membership_id": "uuid-of-manager-membership"
}
```

**Response (success):**
```json
{
  "success": true,
  "user_id": "uuid-of-manager-user",
  "venue_id": "uuid-of-venue"
}
```

### 7. delete-venue
Deletes an entire venue and all of its tenant data. This function:
- Sends logout signals to all users (managers and employees) of the venue via `employee_logout_signals`
- Waits briefly so client apps can show the "Račun obrisan" dialog and log out
- Deletes the venue and all related data (employees, shifts, inventory, logs, etc.) using `ON DELETE CASCADE`
- Deletes auth users that only belonged to this venue

**Endpoint:** `http://127.0.0.1:54321/functions/v1/delete-venue`

**Authorization:** Requires system admin authentication

**Request Body:**
```json
{
  "venue_id": "uuid-of-venue"
}
```

**Response (success):**
```json
{
  "success": true,
  "venue_id": "uuid-of-venue",
  "deleted_user_ids": ["uuid-of-user-1", "uuid-of-user-2"]
}
```

## Running Locally

When serving locally, **you must use `--no-verify-jwt`**. Otherwise you may get **401 Unauthorized / Invalid JWT** when the app calls the function; the gateway verifies the JWT before forwarding, and that can fail in local dev. The function itself still verifies the caller (system admin or manager) inside the handler.

To serve all functions locally:

```bash
cd backend
supabase functions serve --no-verify-jwt
```

To serve a specific function:

```bash
cd backend
supabase functions serve create-venue-manager --no-verify-jwt
```

## Why Edge Functions?

These operations use Edge Functions instead of direct client-side calls because:

1. **Session Management**: `auth.signUp()` automatically logs you in as the new user, losing your current session
2. **Security**: Uses service role key to create users without exposing admin privileges to the client
3. **Transactional**: Can rollback auth user creation if membership insert fails
4. **No RLS Issues**: Operates with elevated privileges to bypass Row Level Security policies

## Deployment

To deploy functions to production:

```bash
cd backend
supabase functions deploy create-venue-manager
supabase functions deploy create-employee
supabase functions deploy logout-employee
supabase functions deploy delete-employee
supabase functions deploy logout-manager
supabase functions deploy delete-manager
supabase functions deploy delete-venue
```
