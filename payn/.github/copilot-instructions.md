## Quick orientation

This repository contains two cooperating parts:
- Backend API: `payn/` — a small Express + MySQL server implemented in `src/index.js` and `src/routes/db.js`.
- Frontend app: `payn_frontend/` — a Flutter project (standard layout, `lib/main.dart`).

Focus your changes on `payn/` unless the task explicitly mentions the Flutter UI.

## Big-picture architecture and data flow

- The backend exposes REST endpoints in `payn/src/index.js`. Main resources are `users`, `transactions` and a ledger table (named both `Ledger` and `Ledgers` in the codebase — watch for inconsistencies).
- Typical flow: a client creates a transaction (`POST /pay`), it is persisted with `Approved = 'NA'`. An approver calls `POST /approve/:tid` which:
  - sets `Approved = 'A'`,
  - moves money by updating `users.Money` for `From` and `To`,
  - increments `Ledgers.Moneypool` for the related ledger.
- Database connection is in `payn/src/routes/db.js` (currently a direct mysql2 connection with hardcoded credentials).

## Key files to read before editing
- `payn/src/index.js` — all routes, SQL and core business logic.
- `payn/src/routes/db.js` — MySQL connection (credentials and connection style).
- `payn/package.json` — start script: `npm run start:dev` (uses `nodemon`).
- `payn_frontend/pubspec.yaml` and `payn_frontend/lib/main.dart` — Flutter frontend (standard project).

## How to run & debug locally (explicit)
- Backend (Windows PowerShell):
  - Install dependencies: `npm install` in `payn/`.
  - Start in dev mode (nodemon): `npm run start:dev` (this runs `nodemon src/index.js`).
  - Or run Node directly: `node src/index.js` (port 8080).
- Frontend (Flutter):
  - Fetch deps: `flutter pub get` in `payn_frontend/`.
  - Run: `flutter run` (or run the desired platform target).

Important: the backend expects a MySQL database named `payn` and default credentials are hardcoded in `src/routes/db.js` (`root`/`root`). Create the DB and tables before running.

## Project-specific conventions & gotchas (must-know)
- SQL heavy: business logic is embedded as inline SQL in routes. Keep SQL changes consistent with table naming/casing.
- Table-name inconsistencies: code references `Ledgers`, `Ledger`, `LedgerID` and `Ledger` in different places. Verify the actual schema and prefer normalizing names when refactoring.
- Field names with reserved words: columns use names like `From` and `To` and are quoted with backticks throughout — preserve that quoting when editing SQL.
- Auth is minimal and inconsistent:
  - Passwords are hashed with `bcrypt` on signup (`/signup`) but some endpoints (e.g., `GET /initialiseapp/:uid/:passhash`) compare `passhash` from URL params directly to the DB — review and correct this flow if authenticating.
- DB API usage: `src/routes/db.js` exports a mysql2 connection. Many route handlers use `await db.query(...)` — verify the connection exports a promise-enabled API (use `.promise()` or `createPool().promise()` when converting).

## Known bugs and places to be cautious (quick list)
- `payexternal` endpoint in `src/index.js` has multiple issues: undefined variables (`from` outside loop, `Amountpaid`), incorrect INSERT parameters, and calls `conn.release()` although no `conn` is declared. Treat this route as unstable.
- `resolve` handler mutates data using `=` instead of `==`/`===` in places and uses inconsistent table names. Test thoroughly before merging changes.
- SQL transactions: `db.beginTransaction()/commit()/rollback()` are used in `payexternal` — ensure the connection/Q promises support transactions; otherwise refactor to a promise-based pool and proper error handling.

## Useful search targets (quick grep tokens)
- "Approved = 'NA'" — pending transaction logic
- "Moneypool" — ledger balance updates
- "Uid" / "Passhash" — authentication
- "LedgerID" — grouping/ledger ownership
- "INSERT INTO transactions" and "UPDATE transactions" — core mutation sites

## Suggested small, safe improvements an agent can make
- Replace `mysql.createConnection(...)` with a promise-enabled pool: `mysql.createPool(...).promise()` and update call sites to use `await db.query(...)` reliably.
- Move DB credentials to an env file and load with `process.env` (do NOT commit secrets).
- Add minimal schema SQL (or a README note) describing the required tables: `users`, `transactions`, `Ledgers` with key columns used by the code (Uid, Passhash, Money, Tid, From, To, Amount, Approved, LedgerID, Moneypool).

## When proposing changes in PRs
- Point to the exact route and SQL you changed (line numbers and original SQL snippet). Show a tiny integration test or curl example demonstrating the fix.
- If changing DB column names or table names, include a migration plan and update all route files that query those names.

## If you're unsure, inspect these examples first
- Approve flow: `payn/src/index.js` around `app.post("/approve/:tid"...)` — this shows the canonical balance update & ledger update logic.
- Signup/login: `app.post("/signup")` and `app.post("/login")` for password hashing and comparison examples.

If anything above is unclear or you'd like me to expand a particular section (for example: add a suggested DB schema or a starter `.env` + migration), say which piece and I'll iterate.
