# Approval System Explained

## Overview
The Payn app uses a smart approval system to ensure transaction accuracy while keeping the UX smooth.

## Transaction States

Every transaction has an `Approved` field with three possible values:

| Value | Meaning | Description |
|-------|---------|-------------|
| `'A'` | Approved | Transaction is confirmed and counts toward debt calculations |
| `'NA'` | Not Approved (Pending) | Waiting for recipient's approval |
| `'R'` | Rejected | Transaction was denied and won't affect balances |

## When Does Approval Happen?

### 🟢 AUTO-APPROVED (Immediate)

**Scenario: Recording an Expense You Paid**
- **Action:** You select "I Paid for Something" and record an expense
- **Transaction:** `From: You, To: You, Amount: $100`
- **Approval:** ✅ **AUTO-APPROVED** (`Approved = 'A'`)
- **Reasoning:** You're stating a fact: "I already paid for this." No approval needed!
- **Result:** Immediately shows up in debt calculations

**Example:**
```
You paid $100 for dinner with 4 friends
→ Transaction created: From=You, To=You, Amount=100, Approved='A'
→ Each friend now owes you $25 (shows immediately in their dashboard)
```

### 🟡 REQUIRES APPROVAL (Pending)

**Scenario: Settling a Debt with Someone**
- **Action:** You select "Settle Up with Someone" to pay back money you owe
- **Transaction:** `From: You, To: Recipient, Amount: $50`
- **Approval:** ⏳ **PENDING** (`Approved = 'NA'`)
- **Reasoning:** The recipient needs to confirm they received your money
- **Result:** Won't affect debt calculations until recipient approves

**Example:**
```
You owe Alice $50 and want to pay her back
→ Transaction created: From=You, To=Alice, Amount=50, Approved='NA'
→ Alice sees it in her "Approvals" screen
→ Alice approves it → Approved='A' → Your debt decreases by $50
→ If Alice rejects → Approved='R' → No effect on balances
```

## How Debts Are Calculated

The debt calculation endpoint (`GET /ledgers/:id/debts`) uses this SQL:

```sql
SELECT `From`, `To`, Amount 
FROM transactions 
WHERE LedgerID = ? 
  AND Approved = 'A'      -- Only approved transactions
  AND Resolved = 'NA'     -- Only unresolved (not settled yet)
```

**Key Points:**
- ✅ Only `Approved = 'A'` transactions count
- ✅ Only `Resolved = 'NA'` (not yet resolved) transactions count
- ❌ Pending (`'NA'`) transactions are ignored
- ❌ Rejected (`'R'`) transactions are ignored
- ❌ Resolved (`Resolved = 'Y'`) transactions are ignored

## User Flows

### Flow 1: Recording an Expense (Auto-Approved)

```
1. You: "I paid $120 for groceries for the group"
   ↓
2. App: Creates transaction (From=You, To=You, Amount=120, Approved='A')
   ↓
3. System: Calculates debts immediately
   ↓
4. Result: Each member sees they owe you money in their dashboard
```

**Timeline:**
- ⏱️ **Instant:** Transaction approved and debts update immediately
- 🔔 No approval notification needed
- 📊 Shows up in everyone's debt calculations right away

### Flow 2: Settling a Debt (Requires Approval)

```
1. Bob: "I owe Alice $30, let me pay her back"
   ↓
2. App: Creates transaction (From=Bob, To=Alice, Amount=30, Approved='NA')
   ↓
3. Alice: Sees pending transaction in "Approvals" screen
   ↓
4. Alice: Reviews and clicks "Approve" ✅
   ↓
5. System: Updates Approved='A' and recalculates debts
   ↓
6. Result: Bob's debt to Alice decreases by $30
```

**Timeline:**
- ⏱️ **Pending:** Transaction waits for Alice's approval
- 🔔 Alice gets notification in Approvals screen
- ⏳ Debt doesn't change until Alice approves
- 📊 After approval: Bob's debt instantly updates

### Flow 3: Settlement System (Auto-Approved)

```
1. You: Click "Pay Now" on dashboard debt card
   ↓
2. App: Uses settlement endpoint (POST /ledgers/:id/settle)
   ↓
3. System: Creates multiple transactions to clear your net debt
   ↓
4. Transactions: All created with Approved='A' (auto-approved)
   ↓
5. Result: Your debts are cleared immediately
```

**Why auto-approved?**
- Settlement is a ledger-level operation
- You're paying into the "money pool"
- System automatically distributes to creditors proportionally
- All parties benefit (you pay debts, creditors receive)

## Approval Screen

**What appears in the Approvals screen?**
- All transactions where `To = You` and `Approved = 'NA'`
- These are people claiming they paid you money
- You need to confirm you actually received it

**Actions you can take:**
- ✅ **Approve:** Confirms transaction, updates debts
- ❌ **Reject:** Denies transaction, no effect on balances

## Why This System?

### Trust & Verification
- **Self-reporting expenses:** No approval needed (you control your own records)
- **Money transfers:** Recipient must confirm (prevents false claims)

### User Experience
- **Fast expense recording:** No waiting for approval
- **Accurate debt tracking:** Only counts confirmed money transfers
- **Dispute resolution:** Recipients can reject incorrect claims

### Example Scenario: Why Approval Matters

**Without Approval (Bad):**
```
Scenario: Bob claims he paid you $100, but he didn't actually pay
Problem: Your debt to Bob instantly decreases by $100 (incorrect!)
Result: False debt records
```

**With Approval (Good):**
```
Scenario: Bob claims he paid you $100
Your screen: Shows pending transaction in Approvals
You review: "I didn't receive this money"
You reject: Transaction marked Approved='R', no debt change
Result: Accurate debt records
```

## Database Schema Reference

```sql
CREATE TABLE transactions (
    Tid INT PRIMARY KEY AUTO_INCREMENT,
    `From` INT NOT NULL,              -- Sender's Uid
    `To` INT NOT NULL,                -- Recipient's Uid
    Amount DECIMAL(10, 2) NOT NULL,   -- Transaction amount
    Approved ENUM('A', 'NA', 'R'),    -- A=Approved, NA=Pending, R=Rejected
    Resolved ENUM('Y', 'NA'),         -- Y=Settled, NA=Unresolved
    LedgerID INT,                     -- Associated ledger
    Description TEXT,                 -- Transaction description
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

## Common Questions

### Q: Why is my expense not showing in debts?
**A:** Check if:
1. Transaction was approved (`Approved = 'A'`)
2. Transaction is unresolved (`Resolved = 'NA'`)
3. Transaction has correct LedgerID

**Solution:** With the new system, expense records are auto-approved, so they show immediately!

### Q: Why do I need to approve money someone sent me?
**A:** To prevent fraud. Without approval, anyone could claim they paid you and reduce their debt.

### Q: What happens if I reject a transaction?
**A:** It's marked `Approved = 'R'` and never affects debt calculations. It stays in the database for audit purposes.

### Q: Can I change an approval decision?
**A:** Currently no. Once approved or rejected, it's final. This ensures transaction integrity.

### Q: What if someone never approves my settlement?
**A:** This is a limitation of the current system. Future enhancement: Auto-approve after X days or allow ledger admins to intervene.

## Implementation Details

### Backend Logic (index.js)

```javascript
app.post("/pay", async (req, res) => {
    const { From, To, Amount, LedgerID, Description } = req.body;
    
    // Auto-approve expense records (From === To)
    // Require approval for debt settlements (From !== To)
    const isExpenseRecord = (From === To);
    const approvalStatus = isExpenseRecord ? 'A' : 'NA';
    
    await db.query(`
        INSERT INTO transactions 
        (\`From\`, \`To\`, Amount, Approved, LedgerID, Description) 
        VALUES (?, ?, ?, ?, ?, ?);`, 
        [From, To, Amount, approvalStatus, LedgerID, Description]
    );
});
```

### Debt Calculation Query

```javascript
app.get("/ledgers/:ledgerId/debts", async (req, res) => {
    const [transactions] = await db.query(`
        SELECT \`From\`, \`To\`, Amount 
        FROM transactions 
        WHERE LedgerID = ? 
          AND Approved = 'A'      -- Only approved
          AND Resolved = 'NA'     -- Only unresolved
    `, [ledgerId]);
    
    // Calculate net balances...
});
```

## Future Enhancements

1. **Automatic Approval Timeout**
   - Auto-approve settlements after 48 hours if no response
   - Configurable per ledger

2. **Admin Override**
   - Ledger admins can force-approve disputed transactions
   - Requires admin role verification

3. **Dispute System**
   - Allow comments on rejected transactions
   - Provide evidence/receipts for expenses

4. **Notification System**
   - Push notifications for pending approvals
   - Email reminders for overdue approvals

5. **Bulk Approval**
   - Approve multiple transactions at once
   - Trust mode: Auto-approve from trusted users

## Summary

| Transaction Type | From | To | Auto-Approved? | Why? |
|-----------------|------|-----|----------------|------|
| **Expense Record** | You | You | ✅ Yes | You're recording what you already paid |
| **Debt Settlement** | You | Other | ❌ No | Recipient must confirm receipt |
| **Settlement System** | You | Pool | ✅ Yes | Ledger-level operation, benefits all |

**Key Takeaway:** The approval system balances convenience (auto-approve your own expenses) with security (verify money transfers). This ensures accurate debt tracking while maintaining a smooth user experience.
