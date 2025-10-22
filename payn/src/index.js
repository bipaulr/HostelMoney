const express = require("express");
const bcrypt = require('bcryptjs');
const db = require('./routes/db');
const app = express();
const port = 8080;

// Enable CORS for all routes
app.use((req, res, next) => {
    res.header('Access-Control-Allow-Origin', '*');
    res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
    res.header('Access-Control-Allow-Headers', 'Origin, X-Requested-With, Content-Type, Accept, Authorization');
    
    if (req.method === 'OPTIONS') {
        res.sendStatus(200);
    } else {
        next();
    }
});

app.use(express.json());

app.get("/initialiseapp/:uid/:passhash", async (req, res) => {
    const { uid, passhash } = req.params;
    
    console.log('🔍 Initialise app for user:', uid);

    try {
        // First get the user by Uid
        const [users] = await db.query("SELECT * FROM users WHERE Uid = ?;", [uid]);
        
        if (users.length === 0) {
            console.log('❌ User not found:', uid);
            return res.status(401).json({ error: "Authentication failed" });
        }

        const user = users[0];
        
        // Verify the password
        const isMatch = await bcrypt.compare(passhash, user.Passhash);
        
        if (!isMatch) {
            console.log('❌ Password mismatch for user:', uid);
            return res.status(401).json({ error: "Authentication failed" });
        }

        const [incoming] = await db.query("SELECT * FROM transactions WHERE `To` = ? AND Approved = 'NA';", [uid]);
        const [outgoing] = await db.query("SELECT * FROM transactions WHERE `From` = ? AND Approved = 'NA';", [uid]);

        console.log(`📊 Found ${incoming.length} incoming, ${outgoing.length} outgoing transactions`);

        // Return in the format expected by Flutter app
        res.json({ 
            Incoming: incoming, 
            Outgoing: outgoing 
        });

    } catch (err) {
        console.error('Error in initialiseapp:', err);
        res.status(500).json({ error: "Server error" });
    }
});

app.post("/approve/:tid", async (req, res) => {
    const { tid } = req.params;

    try {
        await db.query("UPDATE transactions SET Approved = 'A' WHERE Tid = ?;", [tid]);

        const [[transaction]] = await db.query("SELECT `From`, `To`, Amount FROM transactions WHERE Tid = ?;", [tid]);
        const { From, To, Amount } = transaction;

        await db.query("UPDATE users SET Money = Money - ? WHERE Uid = ?;", [Amount, From]);
        await db.query("UPDATE users SET Money = Money + ? WHERE Uid = ?;", [Amount, To]);

        await db.query("UPDATE Ledgers SET Moneypool = Moneypool + ? WHERE LedgerID = (SELECT LedgerID FROM transactions WHERE Tid = ?);", [Amount, tid]);

        res.send("Transaction approved and balances updated.");
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Approval failed" });
    }
});

app.post("/pay", async (req, res) => {
    const { From, To, Amount, LedgerID, Description } = req.body;
    
    console.log('💰 Payment request:', { From, To, Amount, LedgerID, Description });

    try {
        // LOGIC: 
        // If From === To (user recording an expense they paid for the group)
        //   → Auto-approve (no need for approval - they already paid!)
        // If From !== To (user settling debt with someone)
        //   → Pending approval (recipient needs to confirm they received money)
        const isExpenseRecord = (From === To);
        const approvalStatus = isExpenseRecord ? 'A' : 'NA';
        
        console.log(`📋 Transaction type: ${isExpenseRecord ? 'EXPENSE RECORD (auto-approved)' : 'DEBT SETTLEMENT (needs approval)'}`);

        const result = await db.query(`
            INSERT INTO transactions (\`From\`, \`To\`, Amount, Approved, LedgerID, Description) 
            VALUES (?, ?, ?, ?, ?, ?);`, 
            [From, To, Amount, approvalStatus, LedgerID, Description]);

        console.log('✅ Payment created:', result);
        
        if (isExpenseRecord) {
            res.status(201).json({ 
                message: "Expense recorded successfully! (Auto-approved)", 
                autoApproved: true 
            });
        } else {
            res.status(201).json({ 
                message: "Transaction created and pending approval.", 
                autoApproved: false 
            });
        }
    } catch (err) {
        console.error('❌ Payment error:', err);
        res.status(500).json({ error: "Payment failed: " + err.message });
    }
});

// Direct payment (immediate transfer without approval)
app.post("/pay-direct", async (req, res) => {
    const { From, To, Amount, Description } = req.body;

    try {
        // Check if sender has enough money
        const [sender] = await db.query("SELECT Money FROM users WHERE Uid = ?;", [From]);
        if (sender.length === 0 || sender[0].Money < Amount) {
            return res.status(400).json({ error: "Insufficient funds" });
        }

        // Check if recipient exists
        const [recipient] = await db.query("SELECT Uid FROM users WHERE Uid = ?;", [To]);
        if (recipient.length === 0) {
            return res.status(400).json({ error: "Recipient not found" });
        }

        // Start transaction
        await db.query("START TRANSACTION;");

        // Deduct from sender
        await db.query("UPDATE users SET Money = Money - ? WHERE Uid = ?;", [Amount, From]);
        
        // Add to recipient
        await db.query("UPDATE users SET Money = Money + ? WHERE Uid = ?;", [Amount, To]);
        
        // Record the transaction
        await db.query(`
            INSERT INTO transactions (\`From\`, \`To\`, Amount, Approved, Description) 
            VALUES (?, ?, ?, 'A', ?);`, 
            [From, To, Amount, Description]);

        await db.query("COMMIT;");
        res.status(200).json({ message: "Payment sent successfully." });
    } catch (err) {
        await db.query("ROLLBACK;");
        console.error(err);
        res.status(500).json({ error: "Direct payment failed" });
    }
});

app.post("/signup", async (req, res) => {
  console.log('🔵 Signup endpoint called with:', req.body);
  const { Uid, Passhash, Uname } = req.body; 

  if (!Uid || !Passhash) {
    console.log('❌ Missing Uid or Passhash');
    return res.status(400).json({ error: "Uid and password required" });
  }

  try {
    console.log('🔍 Checking if user exists...');
    // Check if user already exists
    const [existingUsers] = await db.query("SELECT Uid FROM users WHERE Uid = ?;", [Uid]);
    if (existingUsers.length > 0) {
      console.log('❌ User already exists');
      return res.status(400).json({ error: "User already exists" });
    }

    console.log('🔐 Hashing password...');
    const hashedPassword = await bcrypt.hash(Passhash, 10);
    const displayName = Uname || Uid; // Use Uname if provided, otherwise use Uid

    console.log('💾 Inserting user into database...');
    await db.query("INSERT INTO users (Uid, Uname, Passhash, Money) VALUES (?, ?, ?, 1000.00);", 
      [Uid, displayName, hashedPassword]);

    console.log('✅ User registered successfully');
    res.status(201).json({ message: "User registered successfully." });
  } catch (err) {
    console.error('❌ Signup error:', err);
    console.error('Error details:', err.message, err.code, err.sqlMessage);
    res.status(500).json({ error: "Signup failed: " + (err.sqlMessage || err.message) });
  }
});

app.post("/login", async (req, res) => {
  const { Uid, Passhash } = req.body;

  try {
    const [[user]] = await db.query("SELECT * FROM users WHERE Uid = ?;", [Uid]);

    if (!user) {
      return res.status(401).json({ error: "Invalid credentials" });
    }

    const isMatch = await bcrypt.compare(Passhash, user.Passhash);

    if (!isMatch) {
      return res.status(401).json({ error: "Invalid credentials" });
    }

    res.status(200).json({ message: "Login successful" });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Login failed" });
  }
});



/* structure for payexternal{
  "FromList": ["user1", "user2", "user3"],
  "To": "recipient_user",
  "Amount": 100,
  "LedgerID": "L12345",
  "Description1": "Monthly contribution",
  "Amountpaid": int(paidamountbyfinaluser)
}*/

// 1for unresolved, 0 for resolved

app.post("/payexternal", async (req, res) => {
    const { FromList, To, Amount, LedgerID, Description } = req.body;

    if (!Array.isArray(FromList) || FromList.length === 0) {
        return res.status(400).json({ error: "FromList must be a non-empty array" });
    } 

    try {
        await db.beginTransaction();
        //after paying to external
        for (const from of FromList) {
            await db.query(`
                INSERT INTO transactions (\`From\`, \`To\`, Amount, Resolved, LedgerID, Description)
                VALUES (?, ?, ?, ?, ?, ?);`,
                [from, LedgerID, Amount, 1, LedgerID, Description]
            );
        }
        await db.query(`insert into transactions (\`From\`, \`To\`,Amount,LedgerID,Description)
          values (?,?,?,?,?);`,
          [from,"external", Amountpaid,LedgerID, Description])

        await db.query(`insert into transactions (\`From\`, \`To\`, Amount, Resolved, LedgerID, Description)
          values (?, ?, ?, ?, ?, ?);`,
          [LedgerID, from, Amountpaid, 1, LedgerID, Description]
        );

        await db.commit();
        res.status(201).json({ message: "Transactions created and pending approval." });

    } catch (err) {
        await db.rollback();
        console.error(err);
        res.status(500).json({ error: "Payment failed" });
    } finally {
        conn.release();
    }
});

//to the popup selecting friends, add ledger selection as well

//req.amount has money in ledger
app.post("/resolve",async (req,res)=>{
  const [list]=await db.query("select Tid,Amount,To from Transactions where From=? and Resolved=1",[req.body.LedgerID]);
  const [Amount]=await db.query("select Moneypool from Ledger where LedgerID=?",[req.body.LedgerID]);
  const todo=[]
  let to=0;
  let i=0;
  let j=0;
  let q=[]
  while(i<list.length){
    element=list[i]
    if(element.Amount>=Amount) break
    if(element.Amount<Amount){
      todo[to]={
        Amount:element.Amount-Amount,
        Tid:element.Tid
      }
    }
    i++;
  };
  todo.forEach(async (element)=>{
    if(element.Amount>0){
      await db.query("update Transactions set Amount=? where Tid=?",[element.Amount,element.Tid]);
    }
    else if(element.Amount=0){
      await db.query("update Transactions set Amount=?,Resolved=0 where Tid=?",[element.Amount,element.Tid]);
    }
  }
  )
});

// Ledger Management
app.post("/ledgers/create", async (req, res) => {
    const { LedgerID, Name, Description, Creator } = req.body;

    try {
        await db.query(`
            INSERT INTO ledgers (LedgerID, Name, Description, Creator, Moneypool) 
            VALUES (?, ?, ?, ?, 0);`, 
            [LedgerID, Name, Description, Creator]);

        // Add creator as member
        await db.query(`
            INSERT INTO ledger_members (LedgerID, Uid, Role) 
            VALUES (?, ?, 'admin');`, 
            [LedgerID, Creator]);

        res.status(201).json({ message: "Ledger created successfully." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Ledger creation failed" });
    }
});

app.delete("/ledgers/:ledgerId", async (req, res) => {
    const { ledgerId } = req.params;
    const { Uid } = req.body;

    try {
        // Check if user is admin of the ledger
        const [members] = await db.query(
            "SELECT Role FROM ledger_members WHERE LedgerID = ? AND Uid = ?;", 
            [ledgerId, Uid]
        );

        if (members.length === 0 || members[0].Role !== 'admin') {
            return res.status(403).json({ error: "Only admins can delete ledgers" });
        }

        // Delete ledger and related data
        await db.query("DELETE FROM ledger_members WHERE LedgerID = ?;", [ledgerId]);
        await db.query("DELETE FROM ledgers WHERE LedgerID = ?;", [ledgerId]);

        res.status(200).json({ message: "Ledger deleted successfully." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Ledger deletion failed" });
    }
});

app.get("/ledgers/:uid", async (req, res) => {
    const { uid } = req.params;

    try {
        const [ledgers] = await db.query(`
            SELECT l.*, lm.Role 
            FROM ledgers l 
            JOIN ledger_members lm ON l.LedgerID = lm.LedgerID 
            WHERE lm.Uid = ?;`, 
            [uid]);

        res.json({ ledgers });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to fetch ledgers" });
    }
});

// Friends Management
app.post("/friends/add", async (req, res) => {
    const { Uid, FriendUid } = req.body;

    try {
        // Check if both users exist
        const [user1] = await db.query("SELECT Uid FROM users WHERE Uid = ?;", [Uid]);
        const [user2] = await db.query("SELECT Uid FROM users WHERE Uid = ?;", [FriendUid]);

        if (user1.length === 0 || user2.length === 0) {
            return res.status(400).json({ error: "One or both users not found" });
        }

        // Check if friendship already exists
        const [existing] = await db.query(
            "SELECT * FROM friends WHERE (Uid = ? AND FriendUid = ?) OR (Uid = ? AND FriendUid = ?);", 
            [Uid, FriendUid, FriendUid, Uid]
        );

        if (existing.length > 0) {
            return res.status(400).json({ error: "Friendship already exists" });
        }

        // Add friendship (bidirectional)
        await db.query("INSERT INTO friends (Uid, FriendUid) VALUES (?, ?);", [Uid, FriendUid]);
        await db.query("INSERT INTO friends (Uid, FriendUid) VALUES (?, ?);", [FriendUid, Uid]);

        res.status(201).json({ message: "Friend added successfully." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to add friend" });
    }
});

app.delete("/friends/remove", async (req, res) => {
    const { Uid, FriendUid } = req.body;

    try {
        // Remove friendship (bidirectional)
        await db.query("DELETE FROM friends WHERE (Uid = ? AND FriendUid = ?) OR (Uid = ? AND FriendUid = ?);", 
            [Uid, FriendUid, FriendUid, Uid]);

        res.status(200).json({ message: "Friend removed successfully." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to remove friend" });
    }
});

app.get("/friends/:uid", async (req, res) => {
    const { uid } = req.params;

    try {
        const [friends] = await db.query(`
            SELECT u.Uid, u.Uname 
            FROM users u 
            JOIN friends f ON u.Uid = f.FriendUid 
            WHERE f.Uid = ?;`, 
            [uid]);

        res.json({ friends });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to fetch friends" });
    }
});

// Ledger member management
app.post("/ledgers/:ledgerId/members/add", async (req, res) => {
    const { ledgerId } = req.params;
    const { Uid, Role = 'member', RequesterId } = req.body;

    try {
        // Check if requester is admin or creator
        const [ledger] = await db.query("SELECT Creator FROM ledgers WHERE LedgerID = ?;", [ledgerId]);
        if (ledger.length === 0) {
            return res.status(404).json({ error: "Ledger not found" });
        }

        const [requesterMember] = await db.query(
            "SELECT Role FROM ledger_members WHERE LedgerID = ? AND Uid = ?;", 
            [ledgerId, RequesterId]
        );

        // Check if requester is creator or admin
        const isCreator = ledger[0].Creator === RequesterId;
        const isAdmin = requesterMember.length > 0 && requesterMember[0].Role === 'admin';

        if (!isCreator && !isAdmin) {
            return res.status(403).json({ error: "Only admins can add members" });
        }

        // Check if user exists
        const [user] = await db.query("SELECT Uid FROM users WHERE Uid = ?;", [Uid]);
        if (user.length === 0) {
            return res.status(404).json({ error: "User not found" });
        }

        // Check if already a member
        const [existing] = await db.query(
            "SELECT * FROM ledger_members WHERE LedgerID = ? AND Uid = ?;", 
            [ledgerId, Uid]
        );
        if (existing.length > 0) {
            return res.status(400).json({ error: "User is already a member of this ledger" });
        }

        // Add member
        await db.query(`
            INSERT INTO ledger_members (LedgerID, Uid, Role) 
            VALUES (?, ?, ?);`, 
            [ledgerId, Uid, Role]);

        console.log(`✅ User ${Uid} added to ledger ${ledgerId} by ${RequesterId}`);
        res.status(201).json({ message: "Member added to ledger." });
    } catch (err) {
        console.error('❌ Error adding member:', err);
        res.status(500).json({ error: "Failed to add member: " + err.message });
    }
});

app.delete("/ledgers/:ledgerId/members/remove", async (req, res) => {
    const { ledgerId } = req.params;
    const { Uid } = req.body;

    try {
        await db.query("DELETE FROM ledger_members WHERE LedgerID = ? AND Uid = ?;", [ledgerId, Uid]);
        res.status(200).json({ message: "Member removed from ledger." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to remove member" });
    }
});

app.get("/ledgers/:ledgerId/members", async (req, res) => {
    const { ledgerId } = req.params;

    try {
        const [members] = await db.query(`
            SELECT u.Uid, u.Uname, lm.Role 
            FROM users u 
            JOIN ledger_members lm ON u.Uid = lm.Uid 
            WHERE lm.LedgerID = ?;`, 
            [ledgerId]);

        res.json({ members });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Failed to fetch members" });
    }
});

// Return all transactions for a ledger (history) with optional filters
app.get("/ledgers/:ledgerId/transactions", async (req, res) => {
    const { ledgerId } = req.params;
    const { approved, resolved, fromDate, toDate } = req.query;

    try {
        let whereConditions = ['t.LedgerID = ?'];
        let params = [ledgerId];

        // Filter by approval status (A, NA, R)
        if (approved) {
            whereConditions.push('t.Approved = ?');
            params.push(approved);
        }

        // Filter by resolved status (0 or 1)
        if (resolved !== undefined) {
            whereConditions.push('t.Resolved = ?');
            params.push(resolved);
        }

        // Filter by date range
        if (fromDate) {
            whereConditions.push('t.created_at >= ?');
            params.push(fromDate);
        }
        if (toDate) {
            whereConditions.push('t.created_at <= ?');
            params.push(toDate);
        }

        const whereClause = whereConditions.join(' AND ');

        const [transactions] = await db.query(`
            SELECT t.Tid, t.\`From\` AS FromUid, fu.Uname AS FromName,
                   t.\`To\` AS ToUid, tu.Uname AS ToName,
                   t.Amount, t.Approved, t.Resolved, t.LedgerID, t.Description, t.created_at
            FROM transactions t
            LEFT JOIN users fu ON t.\`From\` = fu.Uid
            LEFT JOIN users tu ON t.\`To\` = tu.Uid
            WHERE ${whereClause}
            ORDER BY t.Tid ASC;`,
            params
        );

        res.json({ transactions });
    } catch (err) {
        console.error('Failed to fetch ledger transactions', err);
        res.status(500).json({ error: 'Failed to fetch ledger transactions' });
    }
});

// Download ledger transactions as CSV file
app.get("/ledgers/:ledgerId/transactions/export", async (req, res) => {
    const { ledgerId } = req.params;
    const { approved, resolved, fromDate, toDate } = req.query;

    try {
        let whereConditions = ['t.LedgerID = ?'];
        let params = [ledgerId];

        if (approved) {
            whereConditions.push('t.Approved = ?');
            params.push(approved);
        }
        if (resolved !== undefined) {
            whereConditions.push('t.Resolved = ?');
            params.push(resolved);
        }
        if (fromDate) {
            whereConditions.push('t.created_at >= ?');
            params.push(fromDate);
        }
        if (toDate) {
            whereConditions.push('t.created_at <= ?');
            params.push(toDate);
        }

        const whereClause = whereConditions.join(' AND ');

        const [transactions] = await db.query(`
            SELECT t.Tid, t.\`From\` AS FromUid, fu.Uname AS FromName,
                   t.\`To\` AS ToUid, tu.Uname AS ToName,
                   t.Amount, t.Approved, t.Resolved, t.LedgerID, t.Description, t.created_at
            FROM transactions t
            LEFT JOIN users fu ON t.\`From\` = fu.Uid
            LEFT JOIN users tu ON t.\`To\` = tu.Uid
            WHERE ${whereClause}
            ORDER BY t.Tid ASC;`,
            params
        );

        // Generate CSV
        const headers = ['Tid', 'FromUid', 'FromName', 'ToUid', 'ToName', 'Amount', 'Approved', 'Resolved', 'LedgerID', 'Description', 'Created'];
        const csvRows = [headers.join(',')];
        
        transactions.forEach(t => {
            const row = [
                t.Tid,
                t.FromUid || '',
                `"${(t.FromName || '').replace(/"/g, '""')}"`,
                t.ToUid || '',
                `"${(t.ToName || '').replace(/"/g, '""')}"`,
                t.Amount,
                t.Approved || '',
                t.Resolved || '',
                t.LedgerID,
                `"${(t.Description || '').replace(/"/g, '""')}"`,
                t.created_at || ''
            ];
            csvRows.push(row.join(','));
        });

        const csv = csvRows.join('\n');
        const filename = `ledger_${ledgerId}_transactions_${new Date().toISOString().split('T')[0]}.csv`;

        res.setHeader('Content-Type', 'text/csv');
        res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
        res.send(csv);
    } catch (err) {
        console.error('Failed to export ledger transactions', err);
        res.status(500).json({ error: 'Failed to export ledger transactions' });
    }
});

// Get debt balances for all members in a ledger
app.get("/ledgers/:ledgerId/debts", async (req, res) => {
    const { ledgerId } = req.params;
    console.log(`💰 Getting debts for ledger ${ledgerId}`);

    try {
        // Get all approved AND unresolved transactions for this ledger
        const [transactions] = await db.query(`
            SELECT \`From\`, \`To\`, Amount, Description 
            FROM transactions 
            WHERE LedgerID = ? AND Approved = 'A' AND Resolved = 'NA'
        `, [ledgerId]);

        console.log(`📊 Found ${transactions.length} approved unresolved transactions`);

        // Get all members
        const [members] = await db.query(`
            SELECT u.Uid, u.Uname, lm.Role 
            FROM users u 
            JOIN ledger_members lm ON u.Uid = lm.Uid 
            WHERE lm.LedgerID = ?
        `, [ledgerId]);

        console.log(`👥 Found ${members.length} members in ledger`);

        // Calculate net balance for each member
        const balances = {};
        members.forEach(member => {
            balances[member.Uid] = {
                uid: member.Uid,
                uname: member.Uname,
                role: member.Role,
                owes: 0,      // Total amount this person owes to others
                isOwed: 0,    // Total amount others owe to this person
                net: 0        // Net balance (positive = owed money, negative = owes money)
            };
        });

        // Process all approved transactions
        transactions.forEach(t => {
            const from = t.From;
            const to = t.To;
            const amount = parseFloat(t.Amount);
            const description = t.Description || '';

            // SPECIAL CASE: Expense recording (From === To)
            // Means: "I (From) paid Amount for the group"
            // Everyone else owes their share to the payer
            if (from === to) {
                console.log(`📝 Expense record: User ${from} paid ${amount} for the group`);
                
                // Check if this is a custom split (description contains split details)
                const customSplitMatch = description.match(/\[Custom split: ([^\]]+)\]/);
                
                if (customSplitMatch) {
                    // Parse custom split amounts
                    console.log(`✏️ Custom split detected`);
                    const splitText = customSplitMatch[1];
                    // Format: "Alice $40.00, Bob $30.00, Charlie $20.00"
                    const splits = splitText.split(',').map(s => s.trim());
                    
                    splits.forEach(split => {
                        const match = split.match(/(.+?)\s+\$([0-9.]+)/);
                        if (match) {
                            const memberName = match[1].trim();
                            const memberAmount = parseFloat(match[2]);
                            
                            // Find member by name
                            const member = members.find(m => m.Uname === memberName);
                            if (member && member.Uid !== from && balances[member.Uid]) {
                                // This person owes the payer their custom amount
                                balances[member.Uid].owes += memberAmount;
                                balances[member.Uid].net -= memberAmount;
                                
                                // The payer is owed this custom amount
                                balances[from].isOwed += memberAmount;
                                balances[from].net += memberAmount;
                                
                                console.log(`  → ${memberName} owes $${memberAmount}`);
                            }
                        }
                    });
                } else {
                    // Equal split among all members
                    console.log(`📊 Equal split among ${members.length} members`);
                    const perPersonShare = amount / members.length;
                    
                    // The payer should be owed money by everyone else
                    if (balances[from]) {
                        members.forEach(member => {
                            if (member.Uid !== from && balances[member.Uid]) {
                                // Each other person owes the payer their share
                                balances[member.Uid].owes += perPersonShare;
                                balances[member.Uid].net -= perPersonShare;
                                
                                // The payer is owed by each other person
                                balances[from].isOwed += perPersonShare;
                                balances[from].net += perPersonShare;
                            }
                        });
                    }
                }
            } else {
                // NORMAL CASE: Direct debt settlement (From pays To)
                // From owes money, To is owed money
                console.log(`💸 Debt settlement: User ${from} pays ${amount} to User ${to}`);
                if (balances[from]) {
                    balances[from].owes += amount;
                    balances[from].net -= amount;
                }
                if (balances[to]) {
                    balances[to].isOwed += amount;
                    balances[to].net += amount;
                }
            }
        });

        // Convert to array and sort by net balance
        const debts = Object.values(balances).sort((a, b) => b.net - a.net);
        console.log(`✅ Calculated debts for ${debts.length} members`);

        res.json({ debts });
    } catch (err) {
        console.error('Failed to fetch ledger debts', err);
        res.status(500).json({ error: 'Failed to fetch ledger debts' });
    }
});

// Settle user's debt in a ledger
// POST /ledgers/:ledgerId/settle
// Body: { userId: string, amount: number }
// Automatically creates transactions to pay creditors based on net balances
app.post('/ledgers/:ledgerId/settle', async (req, res) => {
    const { ledgerId } = req.params;
    const { userId, amount } = req.body;

    console.log(`💰 Settle request: User ${userId} paying $${amount} to ledger ${ledgerId}`);

    if (!userId || !amount) {
        return res.status(400).json({ error: 'userId and amount are required' });
    }

    if (amount <= 0) {
        return res.status(400).json({ error: 'Amount must be positive' });
    }

    try {
        // Verify user is member of ledger
        const [memberCheck] = await db.query(
            'SELECT * FROM ledger_members WHERE LedgerID = ? AND Uid = ?',
            [ledgerId, userId]
        );

        if (memberCheck.length === 0) {
            return res.status(403).json({ error: 'User is not a member of this ledger' });
        }

        // Get current debt balances for all members
        const [transactions] = await db.query(
            'SELECT `From`, `To`, Amount FROM transactions WHERE LedgerID = ? AND Approved = ? AND Resolved = ?',
            [ledgerId, 'A', 'NA']
        );

        // Calculate net balances
        const balances = {};
        
        // Initialize all members
        const [members] = await db.query(
            'SELECT lm.Uid, u.Uname FROM ledger_members lm JOIN users u ON lm.Uid = u.Uid WHERE lm.LedgerID = ?',
            [ledgerId]
        );

        members.forEach(member => {
            balances[member.Uid] = {
                uid: member.Uid,
                uname: member.Uname,
                owes: 0,      // Total paid out
                isOwed: 0,    // Total received
                net: 0        // isOwed - owes (positive = owed money, negative = owes money)
            };
        });

        // Calculate balances
        transactions.forEach(t => {
            const from = t.From;
            const to = t.To;
            const amount = parseFloat(t.Amount);

            if (balances[from]) balances[from].owes += amount;
            if (balances[to]) balances[to].isOwed += amount;
        });

        // Calculate net balances
        Object.keys(balances).forEach(uid => {
            balances[uid].net = balances[uid].isOwed - balances[uid].owes;
        });

        // Check user's debt
        const userBalance = balances[userId];
        if (!userBalance) {
            return res.status(404).json({ error: 'User balance not found' });
        }

        const userDebt = -userBalance.net; // Negative net means user owes money
        if (userDebt <= 0.01) {
            return res.status(400).json({ error: 'User has no debt to settle', currentDebt: 0 });
        }

        // Amount cannot exceed debt
        const settlementAmount = Math.min(amount, userDebt);

        console.log(`📊 User owes: $${userDebt.toFixed(2)}, Settlement amount: $${settlementAmount.toFixed(2)}`);

        // Get all creditors (people with positive net balance)
        const creditors = Object.values(balances)
            .filter(b => b.net > 0.01 && b.uid !== userId)
            .sort((a, b) => b.net - a.net); // Sort by highest creditor first

        if (creditors.length === 0) {
            return res.status(400).json({ error: 'No creditors found in ledger' });
        }

        // Distribute settlement amount to creditors proportionally
        const totalOwed = creditors.reduce((sum, c) => sum + c.net, 0);
        const settlements = [];
        let remainingAmount = settlementAmount;

        for (const creditor of creditors) {
            if (remainingAmount <= 0.01) break;

            // Calculate proportional share
            const proportion = creditor.net / totalOwed;
            const paymentAmount = Math.min(
                remainingAmount,
                settlementAmount * proportion,
                creditor.net
            );

            if (paymentAmount > 0.01) {
                settlements.push({
                    to: creditor.uid,
                    toName: creditor.uname,
                    amount: parseFloat(paymentAmount.toFixed(2))
                });
                remainingAmount -= paymentAmount;
            }
        }

        console.log(`💸 Creating ${settlements.length} settlement transactions`);

        // Create transactions in database
        const createdTransactions = [];
        const connection = await db.getConnection();
        
        try {
            await connection.beginTransaction();

            for (const settlement of settlements) {
                const [result] = await connection.query(
                    `INSERT INTO transactions (\`From\`, \`To\`, Amount, LedgerID, Approved, Resolved, Description, created_at) 
                     VALUES (?, ?, ?, ?, 'A', 'NA', ?, NOW())`,
                    [
                        userId,
                        settlement.to,
                        settlement.amount,
                        ledgerId,
                        `Debt settlement payment to ${settlement.toName}`
                    ]
                );

                createdTransactions.push({
                    tid: result.insertId,
                    from: userId,
                    to: settlement.to,
                    toName: settlement.toName,
                    amount: settlement.amount
                });
            }

            // Update ledger money pool
            const totalSettled = settlements.reduce((sum, s) => sum + s.amount, 0);
            await connection.query(
                'UPDATE ledgers SET Moneypool = Moneypool + ? WHERE LedgerID = ?',
                [totalSettled, ledgerId]
            );

            await connection.commit();
            console.log(`✅ Settlement completed: $${totalSettled.toFixed(2)} distributed to ${settlements.length} creditors`);

            res.json({
                success: true,
                message: 'Settlement completed successfully',
                totalSettled: parseFloat(totalSettled.toFixed(2)),
                previousDebt: parseFloat(userDebt.toFixed(2)),
                remainingDebt: parseFloat(Math.max(0, userDebt - totalSettled).toFixed(2)),
                settlements: createdTransactions
            });

        } catch (err) {
            await connection.rollback();
            throw err;
        } finally {
            connection.release();
        }

    } catch (err) {
        console.error('❌ Failed to settle debt', err);
        res.status(500).json({ error: 'Failed to settle debt', details: err.message });
    }
});

app.listen(port, () => {
    console.log(`🚀 Server started on port ${port}`);
    console.log(`📱 Flutter app should connect to: http://localhost:${port}`);
    console.log(`🌐 CORS enabled for all origins`);
    console.log(`✅ Database connected successfully`);
});
