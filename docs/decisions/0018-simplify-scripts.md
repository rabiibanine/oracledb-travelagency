# 0018: Simplify the project: plain scripts run inside the container

- **Date:** 2026-12-16
- **Status:** Accepted
- **Decided by:** Rabii (asked for it), agent (design)
- **Supersedes:** 0006, 0009, 0012, 0013, 0014, 0017 (in full); 0010 and 0015 (in part, see below)

## Context
After phases 0 to 8 the project worked, but it was hard to follow: 22 shell scripts sourcing a shared `env.sh` full of helper functions (`sysdba_sql`, `rman_script`, `etat_donnees`, `comparer_etats`, `attendre_base`...), every command wrapped in `docker exec` from the host, SQL wrapped in PL/SQL `EXECUTE IMMEDIATE` guards for re-runs, an `ORA_HASH` fingerprint + `diff` system to compare data, a 122-line bash test harness, a demo runner. About 3 000 lines of scripts.
Rabii has to understand and defend every line. The abstraction hid the actual Oracle commands, which are what the module is about.

## Decision
- **Everything runs inside the container** (`docker exec -it oracle-agence bash`, then `sqlplus` / `rman`). Paths are the same in shell, SQL and RMAN. No host-side wrappers, no `env.sh`, no `.env`.
- **One flat `scripts/` folder**, numbered in execution order, file extension = tool: `.sql` (SQL*Plus), `.rman` (RMAN), `.sh` (bash, only where files are copied or deleted, or for the loop).
- **Plain DDL.** Re-runnable scripts start with `DROP ...` statements whose "does not exist" errors on the first run are expected and commented. No PL/SQL guards.
- **Docker named volumes** (`oradata`, `backups`) instead of bind mounts: no `chmod 777` on the host. One `chown` of `/backups` after the first start.
- **Schema:** 5 tables (DESTINATIONS, CLIENTS, VOYAGES, RESERVATIONS, RESERVATIONS_AUDIT), 3 220 generated rows. PAIEMENTS dropped (not required, it doubled the generator and package size).
- **Generator:** one readable PL/SQL block with plain loops, seeded (`DBMS_RANDOM.SEED(2026)`). Overbooking is impossible by construction (10 bookings of 1-4 seats per trip, capacity >= 40) instead of in-memory arrays and retries.
- **PL/SQL:** package with 1 function and 4 procedures (one explicit `FOR UPDATE` cursor, one cursor `FOR` loop), 3 triggers, 1 scheduler job. Tests become a commented demonstration script run as `AGENCE_DEV`, ending in `ROLLBACK`.
- **Security tests:** a SQL*Plus script that `CONNECT`s as each account and shows the expected `ORA-` errors, instead of a bash harness. The 1-session limit is shown by hand (two terminals).
- **SERVICE_PDB:** one account `COMPTA` owning one table `OPERATIONS`; the loop inserts + counts every second; continuity = max gap with `LAG` over the latest run.
- **Verification:** `11_verifier.sql` (PDB states, `V$RECOVER_FILE`, row counts, `MARQUEUR` clients) run before the failure and after the restore. No hash snapshots.
- **Manual cold backup:** `tar` of the whole `oradata/XE` + `oradata/dbconfig` folders instead of a file list built from `V$` views.
- **Manual PDB recovery:** `ALTER SESSION SET CONTAINER = agence_pdb; RECOVER AUTOMATIC DATABASE` (verified on 21c XE) instead of `RECOVER DATAFILE <ids>` from the root, so no file numbers are needed.
- **Walkthrough:** the per-phase walkthroughs are replaced by one step-by-step guide per language (`docs/walkthroughs/en/guide.md`, `docs/walkthroughs/fr/guide.md`).
- **Defence:** `docs/soutenance.md` lists the commands to type; no demo runner script.

## Alternatives considered
- Keep the scripts and only write a walkthrough: the walkthrough would have to explain the helper layer instead of Oracle.
- Keep running from the host with `docker exec` in each script: needs the helper functions again (quoting, paths).

## Consequences
- 22 scripts, ~1 300 lines including comments (was ~3 000 lines in 45 files).
- Tested from a wiped database through every step on 2026-12-16 (outputs in `docs/sortie_reference.txt`).
- What stays from older decisions: 0001 (full XE image), 0005 (drop XEPDB1), 0008 (schema-only owner), the nested roles and 20 MB quota from 0010, the archive destination outside the data volume and the failure simulation (`rm` + `CLOSE ABORT`) from 0015, 0016 (report build).
