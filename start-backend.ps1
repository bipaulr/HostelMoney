Write-Host "🚀 Starting Payn Backend Server..." -ForegroundColor Green
Write-Host "📁 Changing to payn directory..." -ForegroundColor Yellow

Set-Location payn

Write-Host "🔧 Installing dependencies..." -ForegroundColor Yellow
npm install

Write-Host "🗄️ Starting server with MySQL database..." -ForegroundColor Yellow
node src/index.js
