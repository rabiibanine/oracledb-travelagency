# 0005: Drop the default XEPDB1

- **Date:** 2026-12-15
- **Status:** Accepted
- **Decided by:** agent (listed as a guess in PLAN.md, not objected to)

## Context
The XE image creates a PDB called `XEPDB1` that the project does not use. Disk space on Rabii's machine is limited (~4 GB free after phase 0), and every full CDB backup would include it.

## Decision
`scripts/sql/00_cdb/00_supprimer_xepdb1.sql` closes and drops it with `INCLUDING DATAFILES`. The CDB then holds only `AGENCE_PDB` and `SERVICE_PDB`.

## Consequences
- Saves ~650 MB on disk and in every full backup.
- Connections to the default service `XEPDB1` (used in gvenzl's docs) no longer work; use `AGENCE_PDB` / `SERVICE_PDB` services.
