const http = require('http');

function testSignup() {
  const postData = JSON.stringify({
    Uid: 'testuser123',
    Passhash: 'password123',
    Uname: 'Test User'
  });

  const options = {
    hostname: 'localhost',
    port: 8080,
    path: '/signup',
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Content-Length': Buffer.byteLength(postData)
    }
  };

  console.log('🔍 Testing signup endpoint...');
  console.log('📤 Sending data:', postData);

  const req = http.request(options, (res) => {
    console.log(`📊 Status: ${res.statusCode}`);
    console.log(`📋 Headers:`, res.headers);

    let data = '';
    res.on('data', (chunk) => {
      data += chunk;
    });

    res.on('end', () => {
      console.log('📥 Response:', data);
      if (res.statusCode === 201) {
        console.log('✅ Signup test successful!');
      } else {
        console.log('❌ Signup test failed!');
      }
    });
  });

  req.on('error', (e) => {
    console.error('❌ Request failed:', e.message);
  });

  req.write(postData);
  req.end();
}

testSignup();
