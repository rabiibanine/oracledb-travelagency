# 0009: Seeded PL/SQL generator, dates relative to today, triggers off during load

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- `02_generer_donnees.sql` calls `DBMS_RANDOM.SEED(2026)`, so every run produces the same rows (checked with an `ORA_HASH` sum before and after a re-run). Dates are offsets from `SYSDATE`, so on another day the dates shift but everything else stays identical; this keeps trips around "today" for the demo (past, ongoing, future trips).
- Seat counts are tracked in PL/SQL arrays, so no trip is overbooked; cancelled bookings free their seats; amounts and payments are consistent. `03_verifier_donnees.sql` checks all this.
- The generator disables every trigger of `AGENCE_APP` while loading and re-enables them at the end, because the phase 3 triggers reject bookings on past trips, which the historical data contains.
- Identity columns are reset to 1 on each run so IDs are stable.

## Consequences
The verification snapshot for the restore tests (phase C) must be taken just before the failure, not compared with a fixed file, since dates depend on the day.
