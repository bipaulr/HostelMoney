# Custom Split Feature Documentation

## Overview
Added flexible expense splitting functionality to the PayScreen, allowing users to either split expenses equally among all members or specify custom amounts for each person.

## Changes Made

### 1. New Enum: `SplitType`
```dart
enum SplitType { equal, custom }
```
Defines the two splitting modes available to users.

### 2. New State Variables in `PayScreen`

#### `_splitType`
- Type: `SplitType`
- Default: `SplitType.equal`
- Controls which split mode is active

#### `_customAmountControllers`
- Type: `Map<String, TextEditingController>`
- Stores one text controller per ledger member
- Key: Member's UID (as string)
- Value: Controller for that member's custom amount input

#### `_selectedSplitMembers`
- Type: `List<String>`
- Contains UIDs of all members in the selected ledger
- Initialized when ledger is selected

### 3. Updated Methods

#### `dispose()`
- Now disposes all custom amount controllers to prevent memory leaks
```dart
for (var controller in _customAmountControllers.values) {
  controller.dispose();
}
```

#### `_loadLedgerMembers()`
- Creates a new TextEditingController for each member
- Initializes `_selectedSplitMembers` with all member UIDs
```dart
for (var member in members) {
  final uid = member['Uid'].toString();
  _customAmountControllers[uid] = TextEditingController();
  _selectedSplitMembers.add(uid);
}
```

#### `_submitExpense()`
**New Validation:**
- When custom split is selected, validates that sum of custom amounts matches total amount
- Allows 1 cent tolerance for rounding errors
- Shows error message if amounts don't match

**Enhanced Description:**
- When custom split is used, appends split details to description
- Format: `[Custom split: Alice $50.00, Bob $30.00, Charlie $20.00]`
- Helps with transaction history tracking

### 4. New UI Components

#### Split Type Selector
Two radio buttons in a row:
- **Equal Split**: "Divide equally among all" - Default option
- **Custom Split**: "Set custom amounts" - Allows per-person amounts

Features:
- Visual feedback with blue border on selected option
- Rounded corners for modern look
- Clear labels and subtitles

#### Equal Split Display
When equal split is selected:
- Green background card
- Shows number of members
- Calculates and displays per-person amount: `Each person owes: $X.XX`
- Updates in real-time as total amount changes

#### Custom Split Display
When custom split is selected:
- Orange background card
- Shows total amount at top
- Lists all ledger members with individual amount input fields
- Number input keyboards with decimal support
- Real-time validation summary at bottom

### 5. New Helper Method: `_buildCustomSplitSummary()`

Displays real-time validation feedback for custom splits:

**When amounts match (valid):**
- Green background with checkmark icon
- "Perfect! Amounts match"
- Shows sum vs total comparison

**When amounts don't match (invalid):**
- Red background with warning icon
- "Amounts don't match"
- Shows sum vs total comparison
- Displays difference: "Over by $X.XX" or "Short by $X.XX"

**Features:**
- 1 cent tolerance for floating point precision
- Clear visual feedback (colors and icons)
- Helps user quickly identify and fix discrepancies

## User Flow

### Recording an Expense with Equal Split
1. Select "I Paid for Something"
2. Choose ledger
3. Enter amount (e.g., $100)
4. Enter description (e.g., "Dinner at restaurant")
5. Keep "Equal Split" selected (default)
6. See automatic calculation: "Each person owes: $25.00" (if 4 members)
7. Submit

### Recording an Expense with Custom Split
1. Select "I Paid for Something"
2. Choose ledger
3. Enter amount (e.g., $100)
4. Enter description (e.g., "Groceries")
5. Select "Custom Split"
6. Orange card appears with input fields for each member
7. Enter custom amounts:
   - Alice: $40
   - Bob: $30
   - Charlie: $20
   - David: $10
8. Validation summary shows green "Perfect! Amounts match"
9. Submit

### Error Handling

**If custom amounts don't match total:**
- Red validation summary appears
- Shows "Over by $X.XX" or "Short by $X.XX"
- Submit button will trigger error message
- User must adjust amounts before submitting

**Example error message:**
```
Custom amounts don't match total! Sum: $95.00, Total: $100.00
```

## Backend Integration

### Transaction Creation
- Still creates a single transaction: `From: You, To: You, Amount: Total`
- Backend debt calculation system automatically handles distribution
- Custom split details stored in transaction description for reference

### Description Format
**Equal Split:**
```
Dinner at restaurant
```

**Custom Split:**
```
Groceries [Custom split: Alice $40.00, Bob $30.00, Charlie $20.00, David $10.00]
```

## Benefits

1. **Flexibility**: Handles both equal and unequal expense scenarios
2. **Transparency**: Shows exactly how much each person owes
3. **Validation**: Prevents mistakes with real-time feedback
4. **Audit Trail**: Custom split details saved in description
5. **User-Friendly**: Clear visual design with intuitive controls
6. **Compatibility**: Works with existing debt tracking system

## Common Use Cases

### Equal Split Scenarios:
- Restaurant bills where everyone orders similarly
- Shared transportation costs
- Utility bills split evenly

### Custom Split Scenarios:
- Restaurant where people ordered different amounts
- Groceries where some items are personal
- Event tickets with different price tiers
- Shared services with unequal usage

## Future Enhancements (Potential)

1. **Quick Split Presets**: 50/50, 70/30, etc.
2. **Percentage-Based Splits**: Enter percentages instead of amounts
3. **Item-Level Splitting**: Assign specific items to specific people
4. **Split Templates**: Save common split patterns
5. **Auto-Calculate**: Fill remaining amount for last person
6. **Multiple Transactions**: Create individual transactions for each split instead of storing in description

## Technical Notes

- Custom amount controllers are dynamically created based on ledger members
- Proper cleanup in dispose() prevents memory leaks
- Floating point comparison uses 0.01 tolerance for robustness
- UI updates reactively as users type amounts
- Form validation happens both at UI level and before API call
- Current implementation maintains single transaction model for simplicity
