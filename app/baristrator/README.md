# Baristrator Flutter App

A Flutter application for managing cafés/bars inventory and shifts, built with BLoC/Cubit architecture.

## Architecture

This app uses **BLoC (Cubit)** pattern for state management with the following structure:

```
lib/
├── bloc/
│   ├── auth/
│   │   ├── auth_cubit.dart
│   │   └── auth_state.dart
│   └── venue/
│       ├── venue_cubit.dart
│       └── venue_state.dart
├── models/
│   └── venue.dart
├── screens/
│   ├── login_screen.dart
│   ├── admin_dashboard.dart
│   ├── create_venue_screen.dart
│   ├── venue_details_screen.dart
│   └── add_manager_screen.dart
├── services/
│   └── admin_service.dart
└── main.dart
```

## Features

- ✅ System admin login with authentication
- ✅ View all venues
- ✅ Create new venues with details
- ✅ View venue details
- ✅ Add manager to venue (UI ready, requires Edge Function)
- ✅ Logout functionality
- ✅ BLoC/Cubit state management
- ✅ Material Design 3 UI

## Setup

### App identity and authentication redirects

- iOS Bundle ID / Android production application ID: `ba.baristrator.app`
- Android local flavor application ID: `ba.baristrator.app.local`
- Authentication callback: `ba.baristrator.app://auth-callback`

Before using password recovery with the renamed app, add the callback above to
the hosted Supabase project's **Authentication → URL Configuration → Redirect
URLs**. The local Supabase configuration already includes it; editing the local
configuration does not update the hosted project. Keep any redirects still
needed by installed older builds until those builds are retired.

### 1. Get Supabase Credentials

Run this command to get your Supabase URL and keys:

```bash
cd ../../backend
supabase status
```

### 2. Update Supabase Configuration

Update `lib/main.dart` with the actual values:
- `url`: API URL (usually `http://127.0.0.1:54321`)
- `anonKey`: Publishable key from the output

### 3. Install Dependencies

```bash
flutter pub get
```

### 4. Run the App

```bash
flutter run
```

## BLoC/Cubit Architecture

### Auth Cubit

Manages authentication state:
- `AuthInitial`: Initial state
- `AuthLoading`: Loading during login
- `AuthAuthenticated`: User is logged in (with system admin check)
- `AuthUnauthenticated`: User is logged out
- `AuthError`: Error occurred

**Methods:**
- `login(email, password)`: Login user
- `logout()`: Logout user

### Venue Cubit

Manages venue state:
- `VenueInitial`: Initial state
- `VenueLoading`: Loading venues
- `VenueLoaded`: Venues loaded
- `VenueCreating`: Creating venue
- `VenueCreated`: Venue created
- `VenueError`: Error occurred

**Methods:**
- `loadVenues()`: Load all venues
- `createVenue(...)`: Create new venue

## Default Credentials

- Email: `orhan1pojskic@gmail.com`
- Password: `Orhan1423`

## Screens

### 1. Login Screen
- Email/password authentication
- System admin verification
- Error handling

### 2. Admin Dashboard
- List all venues
- Create new venue button
- Pull to refresh
- Navigate to venue details

### 3. Create Venue Screen
- Venue name (required)
- Address, city, country
- Phone, email
- Timezone selection
- Option to add manager after creation

### 4. Venue Details Screen
- View venue information
- Add manager button

### 5. Add Manager Screen
- Manager name, email, password
- Note: Requires Edge Function for user creation

## Services

### AdminService

Handles all admin-related operations:
- `createVenue()`: Create new venue
- `getVenues()`: Get all venues
- `isSystemAdmin()`: Check if user is system admin
- `assignManagerToVenue()`: Assign manager to venue

## Next Steps

### To Enable Manager Creation

Create a Supabase Edge Function to handle user creation securely:

```bash
cd ../../backend
supabase functions new create-user
```

See the backend documentation for Edge Function implementation.

## State Management Flow

### Login Flow
1. User enters credentials
2. `AuthCubit.login()` called
3. State changes: `AuthInitial` → `AuthLoading` → `AuthAuthenticated` or `AuthError`
4. If authenticated, check system admin status
5. If not admin, logout and show error

### Create Venue Flow
1. User fills venue form
2. `VenueCubit.createVenue()` called
3. State changes: `VenueLoaded` → `VenueCreating` → `VenueCreated` → `VenueLoaded`
4. Show success message
5. Ask if user wants to add manager
6. Reload venues list

## Dependencies

- `flutter_bloc: ^8.1.3` - BLoC state management
- `equatable: ^2.0.5` - Value equality for states
- `supabase_flutter: ^2.5.6` - Supabase client
- `cupertino_icons: ^1.0.6` - iOS icons

## Development

### Adding New Features

1. Create new Cubit in `lib/bloc/`
2. Define states in `*_state.dart`
3. Implement Cubit logic in `*_cubit.dart`
4. Create UI screen in `lib/screens/`
5. Add BlocProvider in `main.dart` if needed
6. Use BlocBuilder/BlocConsumer in widgets

### Testing

Run tests:
```bash
flutter test
```

## Troubleshooting

### Connection Issues
- Ensure Supabase is running: `cd ../../backend && supabase status`
- Check URL and anon key in `main.dart`

### Build Issues
- Run `flutter clean && flutter pub get`
- Check Flutter version: `flutter --version`

### Authentication Issues
- Verify user exists in Supabase Studio
- Check system_admins table has the user
- Check RLS policies are enabled

## License

[To be determined]
