# 🔍 Testing Debt Display on Dashboard

## Current Issue
The dashboard is not showing debts even though the code is in place.

## What I Fixed

### 1. **Backend Endpoint Fix** (`payn/src/index.js`)
- **Problem**: The `/ledgers/:ledgerId/debts` endpoint was counting ALL approved transactions, including already settled ones
- **Fix**: Added `Resolved = 'NA'` filter to only count unresolved transactions
- **New Query**:
  ```sql
  SELECT `From`, `To`, Amount 
  FROM transactions 
  WHERE LedgerID = ? AND Approved = 'A' AND Resolved = 'NA'
  ```

### 2. **Added Debug Logging**
- Added extensive logging in `dashboard_screen.dart` `_loadUserDebts()` method
- Added logging in backend `/ledgers/:ledgerId/debts` endpoint
- You'll now see logs like:
  - `🔍 Starting _loadUserDebts for user: X`
  - `📊 Found X ledgers`
  - `💰 Checking debts for ledger: X`
  - `✅ User owes money in X: $Y`

## How to Test

### Step 1: Ensure Backend is Running
```powershell
cd payn
npm run start:dev
```
You should see:
```
🚀 Server started on port 8080
✅ Database connected successfully
```

### Step 2: Create Test Data

You need to create a scenario where you owe money:

#### Option A: Using the App (Recommended)
1. **Create a ledger** (or use existing one)
2. **Have someone else pay for something** (or simulate it):
   - Open PayScreen
   - Choose "I Paid for Something"
   - Select ledger
   - Enter amount: $100
   - Description: "Test lunch"
   - **Important**: This creates a transaction `From: You, To: You` meaning YOU paid
3. **Admin approves** the transaction (if you're admin, go to Approvals tab)
4. **Check dashboard** - you should see "All Settled!" because you're owed money

#### Option B: Create a Debt Scenario
To actually OWE money, you need someone else to pay for something:

**Scenario: Alice pays $120 for lunch, split among 4 people**

1. **Alice** (or you pretending to be Alice):
   - Opens PayScreen
   - Chooses "I Paid for Something"
   - Amount: $120
   - Description: "Lunch"
   - This creates: `From: Alice, To: Alice, Amount: 120`

2. **Admin approves**

3. **YOU** check dashboard:
   - Your share: $120 / 4 = $30
   - Alice paid: $120, owes: $30, net: +$90 (owed to her)
   - You paid: $0, owe: $30, net: -$30 (you owe)
   - **Dashboard should show**: "You owe $30 to [Ledger Name]"

### Step 3: Check Debug Output

#### In Flutter App (VS Code Debug Console):
```
🔍 Starting _loadUserDebts for user: YOUR_UID
📊 Fetching user ledgers...
📊 Ledgers response: isSuccess=true, data=[...]
✅ Found X ledgers
💰 Checking debts for ledger: Ledger Name (ID: X)
💰 Debts response: isSuccess=true, debts count=X
💰 Debts data: [...]
💰 User debt in Ledger Name: net=-30.0
✅ User owes money in Ledger Name: $30.0
🎯 Final ledgers with debts: 1
```

#### In Backend (Terminal):
```
💰 Getting debts for ledger X
📊 Found X approved unresolved transactions
👥 Found X members in ledger
✅ Calculated debts for X members
```

### Step 4: Verify Database

If still not working, check the database directly:

```sql
-- Check transactions
SELECT * FROM transactions WHERE LedgerID = YOUR_LEDGER_ID;

-- Should show:
-- Tid | From | To | Amount | Approved | Resolved | LedgerID | Description
-- 1   | alice| alice| 120   | A        | NA       | 1        | Lunch

-- Check ledger members
SELECT * FROM ledger_members WHERE LedgerID = YOUR_LEDGER_ID;

-- Should show all members including you
```

## Common Issues

### Issue 1: "All Settled!" shows instead of debts
**Cause**: You don't actually owe money
**Solution**: Make sure someone ELSE paid for something, not you

### Issue 2: No ledgers showing
**Cause**: 
- You're not a member of any ledgers
- Backend not running
**Solution**: 
- Create a ledger and add yourself
- Check backend is running on port 8080

### Issue 3: Transactions not approved
**Cause**: Transactions are still pending
**Solution**: Go to Approvals tab and approve them (need admin rights)

### Issue 4: Network error
**Cause**: Backend not accessible
**Solution**:
- Check backend is running: `http://localhost:8080`
- Check `api_service.dart` has correct base URL
- Check CORS is enabled on backend

## Expected UI States

### State 1: Loading
```
┌─────────────────────────────────────┐
│  ○ ○ ○ (loading spinner)            │
└─────────────────────────────────────┘
```

### State 2: No Debts
```
┌─────────────────────────────────────┐
│  ✅ All Settled! 🎉                 │
│  You have no outstanding debts      │
└─────────────────────────────────────┘
```

### State 3: Has Debts
```
┌─────────────────────────────────────┐
│  ⚠️ Your Debts         $30.00       │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ 💰 Lunch Fund               │   │
│  │ You owe $30.00   [Pay Now]→ │   │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘
```

## Next Steps

1. **Restart both backend and frontend**
   ```powershell
   # Terminal 1
   cd payn
   npm run start:dev
   
   # Terminal 2
   cd payn_frontend
   flutter run
   ```

2. **Check the debug console** for the logs mentioned above

3. **Create test data** following Option B above

4. **Take screenshots** of:
   - Debug console output
   - Dashboard screen
   - Ledger details screen (debt tracking section)

5. **Share results** so we can troubleshoot further if needed

## Architecture Reminder

**How Debt Calculation Works:**

```
Transaction: From: Alice, To: Alice, Amount: 120
Meaning: Alice paid $120 that belongs to the ledger pool

For 4 members (Alice, Bob, Charlie, You):
- Fair share each: $120 / 4 = $30

Alice's balance:
- Paid: $120
- Owes: $30 (her share)
- Net: $120 - $30 = +$90 (she's owed $90)

Your balance:
- Paid: $0
- Owe: $30 (your share)
- Net: $0 - $30 = -$30 (you owe $30)

Dashboard shows debts where net < 0
```

## Quick Test Command

Run this in your Flutter app debug console to manually trigger debt loading:
```dart
// In dashboard, trigger refresh
RefreshIndicator -> Pull down to refresh
// Or press the refresh button in AppBar
```
