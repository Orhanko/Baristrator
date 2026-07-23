# Inventory Logs Feature

## Overview
The inventory logs feature provides a complete audit trail of all inventory changes in each venue. This is especially important when multiple employees are working on the same venue, as it allows managers to track who made which changes and when.

## What's Been Implemented

### 1. Database Schema
- **Table**: `inventory_logs`
- **Migration**: `20260217000000_create_inventory_logs.sql`
- **Fields**:
  - `id`: Unique identifier
  - `venue_id`: Reference to the venue
  - `item_name`: Name of the inventory item
  - `quantity`: Amount involved in the action
  - `unit`: Unit of measurement (kg, bottles, liters, etc.)
  - `action`: Type of action (add, remove, move)
  - `from_location`: Source location (for move/remove)
  - `to_location`: Destination location (for move/add)
  - `employee_name`: Name of the employee who performed the action
  - `notes`: Additional context (e.g., "Expired batch", "Morning delivery")
  - `created_at`: Timestamp of the action

### 2. Models
- **InventoryLog** (`lib/models/inventory_log.dart`): Dart model representing a log entry
  - Includes helper methods for formatting display (quantity, location descriptions)
  - Supports three action types: Add, Remove, Move

### 3. State Management
- **LogsCubit** (`lib/bloc/logs/logs_cubit.dart`): Manages logs state
- **LogsState** (`lib/bloc/logs/logs_state.dart`): State classes for logs
- **LogsService** (`lib/services/logs_service.dart`): Service layer for database operations

### 4. Automatic Log Creation
Logs are automatically created whenever:
- **Stock is added** (delivery): Creates an "Add" log
- **Stock is removed** (waste/expired): Creates a "Remove" log
- **Stock is moved** (between locations): Creates a "Move" log

The log creation is integrated into:
- `ManagerService.addStock()`
- `ManagerService.removeStock()`
- `ManagerService.moveStock()`

### 5. User Interface
- **LogsTab** (`lib/screens/manager/tabs/logs_tab.dart`): Full-featured logs display
  - Dark theme matching the app design
  - "Manager Only" badge in the header
  - Logs grouped by date
  - Color-coded action icons:
    - 🟦 Blue for Move
    - 🟥 Red for Remove
    - 🟩 Green for Add
  - Displays all relevant information:
    - Action type and timestamp
    - Item name and quantity
    - Location details
    - Employee name (if available)
    - Additional notes (if available)
  - Pull-to-refresh functionality
  - Empty state for when no logs exist

## How to Use

### For Developers
When calling inventory operations, you can now pass optional parameters for logging:

```dart
// Add stock with logging
await inventoryCubit.addStock(
  itemId: item.id,
  quantity: 10,
  venueId: venueId,
  employeeName: 'John Doe',  // Optional
  notes: 'Morning delivery',  // Optional
);

// Remove stock with logging
await inventoryCubit.removeStock(
  itemId: item.id,
  quantity: 5,
  venueId: venueId,
  employeeName: 'Jane Smith',  // Optional
  notes: 'Expired batch',  // Optional
);

// Move stock with logging
await inventoryCubit.moveStock(
  venueId: venueId,
  itemName: 'Coffee Beans',
  fromLocation: Location.storage,
  toLocation: Location.bar,
  quantity: 2,
  employeeName: 'Mike Johnson',  // Optional
  notes: 'Restocking bar',  // Optional
);
```

### For Users
1. Navigate to the "Logs" tab in the bottom navigation
2. View all inventory changes in chronological order
3. Pull down to refresh the logs
4. Each log entry shows:
   - What action was performed
   - When it happened
   - Which item was affected
   - How much was added/removed/moved
   - Where it came from/went to
   - Who performed the action (if recorded)
   - Any additional notes

## Database Migration

To apply the migration:
```bash
cd backend
supabase db reset
```

## Security
- Row Level Security (RLS) is enabled on the `inventory_logs` table
- Managers can only view and create logs for their own venues
- System admins can view all logs
- Logs cannot be modified or deleted (audit trail integrity)

## Future Enhancements (Not Implemented Yet)
- Filter logs by employee
- Filter logs by action type
- Search logs by item name
- Export logs to CSV/PDF
- Date range filtering
- Real-time log updates via Supabase subscriptions
