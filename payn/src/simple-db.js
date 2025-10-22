// Simple in-memory database for testing
const users = [];
const transactions = [];

let nextTransactionId = 1;

const db = {
  query: async (sql, params = []) => {
    console.log('SQL:', sql, 'Params:', params);
    
    // Handle user queries
    if (sql.includes('SELECT * FROM users WHERE Uid = ?')) {
      const user = users.find(u => u.Uid === params[0]);
      return [[user]];
    }
    
    if (sql.includes('INSERT INTO users')) {
      const user = {
        Uid: params[0],
        Passhash: params[1],
        Money: 1000 // Default money
      };
      users.push(user);
      return [{ insertId: users.length }];
    }
    
    // Handle transaction queries
    if (sql.includes('SELECT * FROM transactions WHERE `To` = ? AND Approved = \'NA\'')) {
      const userTransactions = transactions.filter(t => t.To === params[0] && t.Approved === 'NA');
      return [userTransactions];
    }
    
    if (sql.includes('SELECT * FROM transactions WHERE `From` = ? AND Approved = \'NA\'')) {
      const userTransactions = transactions.filter(t => t.From === params[0] && t.Approved === 'NA');
      return [userTransactions];
    }
    
    if (sql.includes('INSERT INTO transactions')) {
      const transaction = {
        Tid: nextTransactionId++,
        From: params[0],
        To: params[1],
        Amount: params[2],
        Approved: params[3] || 'NA',
        LedgerID: params[4],
        Description: params[5] || ''
      };
      transactions.push(transaction);
      return [{ insertId: nextTransactionId - 1 }];
    }
    
    if (sql.includes('UPDATE transactions SET Approved = \'A\' WHERE Tid = ?')) {
      const transaction = transactions.find(t => t.Tid == params[0]);
      if (transaction) {
        transaction.Approved = 'A';
      }
      return [{ affectedRows: 1 }];
    }
    
    return [[]];
  }
};

module.exports = db;
