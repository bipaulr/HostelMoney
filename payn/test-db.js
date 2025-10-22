const mysql = require("mysql2/promise");

async function testDatabase() {
  let connection;
  
  try {
    console.log('🔍 Testing database connection...');
    
    // Create connection
    connection = await mysql.createConnection({
      host: 'localhost',
      user: 'root',
      password: 'root',
      database: 'payn'
    });
    
    console.log('✅ Database connected successfully!');
    
    // Test if tables exist
    console.log('🔍 Checking tables...');
    const [tables] = await connection.execute("SHOW TABLES");
    console.log('📋 Available tables:', tables.map(t => Object.values(t)[0]));
    
    // Test users table structure
    console.log('🔍 Checking users table structure...');
    const [userColumns] = await connection.execute("DESCRIBE users");
    console.log('📋 Users table columns:', userColumns);
    
    // Test inserting a user
    console.log('🔍 Testing user insertion...');
    const testUid = 'test_user_' + Date.now();
    const testUname = 'Test User';
    const testPasshash = 'test_hash';
    
    await connection.execute(
      "INSERT INTO users (Uid, Uname, Passhash, Money) VALUES (?, ?, ?, ?)",
      [testUid, testUname, testPasshash, 1000.00]
    );
    
    console.log('✅ Test user inserted successfully!');
    
    // Clean up test user
    await connection.execute("DELETE FROM users WHERE Uid = ?", [testUid]);
    console.log('🧹 Test user cleaned up');
    
    console.log('🎉 Database test completed successfully!');
    
  } catch (error) {
    console.error('❌ Database test failed:', error.message);
    console.error('Full error:', error);
  } finally {
    if (connection) {
      await connection.end();
    }
  }
}

testDatabase();
