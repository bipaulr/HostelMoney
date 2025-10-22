const express = require("express");
const bcrypt = require('bcryptjs');
const db = require('./simple-db');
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

    try {
        // First get the user by Uid
        const [users] = await db.query("SELECT * FROM users WHERE Uid = ?;", [uid]);
        
        if (users.length === 0) {
            return res.status(401).json({ error: "Authentication failed" });
        }

        const user = users[0];
        
        // Verify the password
        const isMatch = await bcrypt.compare(passhash, user.Passhash);
        
        if (!isMatch) {
            return res.status(401).json({ error: "Authentication failed" });
        }

        const [incoming] = await db.query("SELECT * FROM transactions WHERE `To` = ? AND Approved = 'NA';", [uid]);
        const [outgoing] = await db.query("SELECT * FROM transactions WHERE `From` = ? AND Approved = 'NA';", [uid]);

        // Return in the format expected by Flutter app
        res.json({ 
            Incoming: incoming, 
            Outgoing: outgoing 
        });

    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Server error" });
    }
});

app.post("/approve/:tid", async (req, res) => {
    const { tid } = req.params;

    try {
        await db.query("UPDATE transactions SET Approved = 'A' WHERE Tid = ?;", [tid]);
        res.send("Transaction approved and balances updated.");
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Approval failed" });
    }
});

app.post("/pay", async (req, res) => {
    const { From, To, Amount, LedgerID, Description } = req.body;

    try {
        await db.query(`
            INSERT INTO transactions (\`From\`, \`To\`, Amount, Approved, LedgerID, Description) 
            VALUES (?, ?, ?, 'NA', ?, ?);`, 
            [From, To, Amount, LedgerID, Description]);

        res.status(201).json({ message: "Transaction created and pending approval." });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: "Payment failed" });
    }
});

app.post("/signup", async (req, res) => {
  const { Uid, Passhash } = req.body; 

  if (!Uid || !Passhash) {
    return res.status(400).json({ error: "Uid and password required" });
  }

  try {
    const hashedPassword = await bcrypt.hash(Passhash, 10);

    await db.query("INSERT INTO users (Uid, Passhash) VALUES (?, ?);", [Uid, hashedPassword]);

    res.status(201).json({ message: "User registered." });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Signup failed" });
  }
});

app.post("/login", async (req, res) => {
  const { Uid, Passhash } = req.body;

  try {
    const [users] = await db.query("SELECT * FROM users WHERE Uid = ?;", [Uid]);

    if (users.length === 0) {
      return res.status(401).json({ error: "Invalid credentials" });
    }

    const user = users[0];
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

app.listen(port, () => {
    console.log(`🚀 Server started on port ${port}`);
    console.log(`📱 Flutter app should connect to: http://localhost:${port}`);
    console.log(`🌐 CORS enabled for all origins`);
});
