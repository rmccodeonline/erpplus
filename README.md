# ERP Plus

A cross-platform ERP application with Arabic and English support: accounting, inventory, invoices, purchases, parties, currencies, point of sale and an AI assistant.

تطبيق ERP متعدد المنصات يدعم العربية والإنجليزية: محاسبة ومخزون وفواتير ومشتريات وأطراف وعملات ونقطة بيع ومساعد ذكي.

## Structure
| Folder | Description |
|---|---|
| `lib/` | Flutter app (Dart): screens, services, models, localization, theme |
| `server/` | REST API (Node.js, Express): authentication and dashboard |
| `test/`, `server/tests/` | Automated tests |

## Security features (server)
- JWT access tokens (short-lived) and rotating refresh tokens stored as SHA-256 hashes
- Refresh token reuse detection that revokes all sessions
- bcrypt password hashing, account lockout after failed attempts
- Helmet, CORS allow-list, rate limiting

## Run the server
```bash
cd server
cp .env.example .env     # set long random JWT secrets
npm install
npm test
npm start
```
In production, `JWT_ACCESS_SECRET` and `JWT_REFRESH_SECRET` are required, and `CORS_ORIGINS` should list your domains instead of `*`.

## Run the app
```bash
flutter pub get
flutter run --dart-define=API_URL=http://localhost:3000
```

## Author
Rami Mushtaq: [rmccode.online](https://rmccode.online)

## License
All rights reserved. See [LICENSE](LICENSE).
