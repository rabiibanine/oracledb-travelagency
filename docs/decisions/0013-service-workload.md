# 0013: Comptabilité workload = one connection per second + HEARTBEAT table

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
The "continuous queries" on `SERVICE_PDB` are a shell loop that, every second, opens a **new** connection as `COMPTA_USER`, runs a read (aggregate over `ECRITURES`), an insert, a `HEARTBEAT` insert and a commit, and prints one line. Continuity is proven afterwards by the largest gap between consecutive heartbeats (≤ 10 s = OK).

## Alternatives considered
- One long PL/SQL session looping with `DBMS_SESSION.SLEEP`: prints nothing live (DBMS_OUTPUT is flushed at the end), and a single session doesn't show that new logins still work.
- `DBMS_SCHEDULER` job every second: invisible during the demo.

## Consequences
The demo needs two terminals: the workload in one, the failure and restore in the other. `HEARTBEAT` grows ~3 600 rows per hour of workload, which is negligible.
