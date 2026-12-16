# 0017: Defence demo flow

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- `demo/00_preparer_demo.sh` puts the database in a known state before the defence: ARCHIVELOG, old archives deleted with RMAN (`DELETE ARCHIVELOG ALL` after `CROSSCHECK`), fresh manual and RMAN hot backups of AGENCE_PDB. Deleting the archives is safe because both backups are retaken right after.
- `demo/01_demo.sh` runs the existing project scripts step by step with a pause between steps (`DEMO_AUTO=1` removes the pauses for rehearsal). Live restore = **RMAN** by default (shortest to explain); `manuelle` argument switches to the manual one.
- The **NOARCHIVELOG** scenario is not replayed live: it needs a full shutdown and switching the database out of ARCHIVELOG (several minutes). It is presented from the report.
- Fallback: `demo/sortie_reference.txt`, a full recorded run (with the workload in parallel) to show if the live demo fails.
- `demo/DEMO.md`: timed outline (12 min), who speaks when, what to say, recovery actions.

## Consequences
Re-run `00_preparer_demo.sh` before each rehearsal; each run of the failure script adds one marker client, which is harmless.
