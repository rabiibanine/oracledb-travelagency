# 0012: Business rules enforced by triggers, package for the workflow

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- Rules that must hold whatever the entry point (no booking on a departed trip, no overbooking, seat count in sync, audit, no payment on a cancelled booking) are **triggers**, so direct `INSERT`s by a developer are checked too.
- The workflow (create booking with discounts, pay, cancel, expire, monthly report) is in the package `PKG_AGENCE`, with business error codes −20001 to −20030.
- No trigger reads the table it is defined on, to avoid `ORA-04091` (mutating table). The overpayment check, which needs the sum of payments, is therefore in the package, not in the payment trigger.
- `p_creer_reservation` locks the trip row (`SELECT ... FOR UPDATE`) so two simultaneous bookings cannot both take the last seats.
- Expiry rule: pending + no payment + departure within 7 days. A plain "older than 48 h" rule would have cancelled most generated pending bookings on the first night.
- The scheduler job runs daily at 02:00 (not at creation), and its data changes are normal activity; the restore tests take their reference snapshot just before the failure (see 0009).
- Creation scripts check `DBA_ERRORS` and fail on compilation errors, because `CREATE TRIGGER/PACKAGE` with errors only gives a warning.

## Consequences
`EXECUTE` on packages is granted to `ROLE_AGENCE_DEV` in `11_creer_roles.sql`. The read-only role sees `RAPPORTS_MENSUELS` like any other table.
