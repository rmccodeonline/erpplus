# ERP Plus

A cross-platform ERP system for small and medium businesses, built as a **Flutter** client with a **Node.js (Express)** API. It supports Arabic and English, a right-to-left layout and an iOS-style interface.

نظام ERP متعدد المنصات للشركات الصغيرة والمتوسطة: تطبيق Flutter وخادم Node.js، يدعم العربية والإنجليزية.

## Modules
| Module | Purpose |
|---|---|
| **Dashboard** | Sales, purchases and stock indicators at a glance |
| **Accounting** | Chart of accounts, journal entries and financial reports |
| **Inventory** | Items, stock movements and stock levels |
| **Invoices (sales)** | Sales invoices and customer balances |
| **Purchases** | Purchase invoices and supplier balances |
| **Parties** | Customers and suppliers |
| **Currencies** | Multiple currencies and exchange rates |
| **Point of sale (POS)** | Fast checkout screen with local storage (SQLite) |
| **AI assistant** | Natural-language helper that answers questions about the business data |

## Architecture
```
Flutter app (lib/)                     Node.js API (server/)
 screens → services → network   ──►   routes → controllers → db
 secure storage for tokens             middleware: auth, rate limit, errors
 local SQLite for POS                  security: password hashing, tokens
```
| Path | Description |
|---|---|
| `lib/screens/` | One folder per module (accounting, inventory, invoices, pos, ...) |
| `lib/services/` | Business logic and API calls per module |
| `lib/core/` | Localization, theme, network client, security helpers, config |
| `lib/widgets/` | Reusable iOS-style components |
| `server/src/` | Express API: `routes`, `controllers`, `middleware`, `security`, `db` |
| `server/tests/` | API tests (Node test runner) |
| `test/` | Flutter tests |
| `ios/`, `macos/`, `linux/`, `windows/`, `web/` | Platform runners |

## Security design (server)
- Short-lived JWT access tokens and **rotating refresh tokens**, stored only as SHA-256 hashes
- **Reuse detection:** a replayed refresh token revokes the whole session family
- Passwords hashed with bcrypt; temporary lockout after repeated failed logins
- Helmet security headers, CORS allow-list, request rate limiting, input validation
- The server refuses to start in production without strong JWT secrets

## Getting started
**Server**
```bash
cd server
cp .env.example .env      # set long random JWT_ACCESS_SECRET and JWT_REFRESH_SECRET
npm install
npm test
npm start
```
**App**
```bash
flutter pub get
flutter run --dart-define=API_URL=http://localhost:3000
```
In production set `NODE_ENV=production` and list your domains in `CORS_ORIGINS` instead of `*`.

## Technologies
Flutter, Dart, sqflite, flutter_secure_storage, Node.js, Express, JWT, bcrypt, Helmet.

## Author
Rami Mushtaq: [rmccode.online](https://rmccode.online)

## License
All rights reserved. See [LICENSE](LICENSE).
