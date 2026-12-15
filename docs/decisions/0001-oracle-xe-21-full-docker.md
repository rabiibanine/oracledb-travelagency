# 0001: Oracle 21c XE full image in Docker

- **Date:** 2026-12-15
- **Status:** Accepted (2026-12-15: Rabii first asked for the slim image, then agreed to the full one once told slim has no RMAN)
- **Decided by:** Rabii, on the agent's proposal

## Context
We need a CDB with 2 user PDBs, ARCHIVELOG mode and RMAN. Rabii's machine (Arch Linux) already has Docker and the image `gvenzl/oracle-xe:21-slim`.
Checked on 2026-12-15: the `21-slim` image ships `sqlplus`, `dbv` and `orapwd`, but **no `rman`**.

## Decision
Use `gvenzl/oracle-xe:21` (full image) through a `docker/compose.yaml`, with data files and backups bind-mounted to host folders.

## Alternatives considered
- `21-slim`: no RMAN, which rules it out.
- VM with Oracle Linux + EE/XE: heavier on a 5 GB RAM laptop, and slower to reproduce for Yahya.
- Oracle 23ai Free: also possible, but its limits and PDB count would need checking; 21c XE is well documented for this kind of coursework.

## Consequences
- ~3 GB image download and limited disk space; old images/volumes may need to be cleaned up (with Rabii's OK).
- XE limits: 2 GB instance RAM, 12 GB user data, 3 user PDBs. Enough for this project.

## Follow-up (2026-12-15)
The full image was pulled and contains `rman` and `sqlplus`. The `21-slim` image was removed with Rabii's OK to free disk space.
