# DebtFlow

Ghana-first debt and customer-credit management for small businesses.

**Platforms:** Flutter Web + Android  
**Backend:** Supabase (PostgreSQL + Auth + Row Level Security)  
**Currency:** GHS, stored as integer pesewas.

## Product goal
Help businesses record customer credit, track partial payments, calculate outstanding balances, and follow up with customers.

## Repository status
Stage 1 foundation is being implemented:
- Multi-tenant PostgreSQL schema
- Business membership and tenant-isolation policies
- Customer, debt, payment, allocation, and audit tables
- Flutter application scaffold for web and Android
- Supabase configuration through compile-time environment values

This repository is a work in progress. Do not use it for live financial records until the production-readiness checklist is complete.

## Quick start
1. Create a Supabase project.
2. Apply `supabase/migrations/0001_initial_schema.sql` in the Supabase SQL Editor.
3. Install Flutter on a cloud development environment.
4. Run `flutter pub get`.
5. Start the app with:
   ```sh
   flutter run -d chrome --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
   ```
6. Never put a Supabase service-role key in the client app.

## Documentation
- [Security and data model](docs/security-and-data-model.md)
- [Next implementation tasks](docs/implementation-next.md)

## Important financial rules
- Store money as integer pesewas, never floating point.
- Preserve payment history; corrections must be auditable reversals.
- Derive balances from debt records and payment allocations.
- Enforce tenant isolation in PostgreSQL, not only in the UI.
- Verify subscription payments server-side before granting paid access.
