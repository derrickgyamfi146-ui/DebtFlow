# DebtFlow security and data model

## Tenant isolation
All business-owned rows carry a `business_id`. RLS policies use membership checks. The client must never rely on UI filtering as a security boundary.

## Financial integrity
- All money is stored as integer pesewas.
- Debt balances are derived from `debt_balances`.
- Payments are recorded through the atomic `record_payment` RPC.
- Payment allocations must sum exactly to the payment amount.
- Allocations cannot exceed the outstanding amount of a debt.
- Financial rows are not directly editable or deletable by clients.
- Corrections require an auditable reversal workflow in a future migration.

## Onboarding
Call `create_business_for_current_user(p_name, p_phone, p_city)` after authentication. It creates the business and owner membership in one database transaction.

## Roles
Initial schema defines owner, manager, and staff. Role-specific operational restrictions beyond tenant isolation must be completed and tested before inviting staff or public launch.

## Personal data
Customer names and phone numbers are personal data. Before commercial use, implement privacy notice, consent/appropriate lawful basis, export/deletion processes, retention policy, backup/restore drills, incident response, and review obligations under Ghana's Data Protection Act and the Data Protection Commission.

## Production hardening still required
- Role-specific authorization on all writes and RPCs.
- Payment reversal and audit workflow.
- Automated tests for cross-tenant isolation and concurrent payment writes.
- Database backup and restore drills.
- Rate limiting and monitoring.
- Subscription webhook verification.
- Legal/privacy review before public launch.
