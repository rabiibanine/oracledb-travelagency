# Changelog

Dated log of changes to this repo, newest first. Decisions and their reasons are in `docs/decisions/`.

## 2026-12-15 (branch docs/walkthroughs)
- Walkthrough 00 (project setup + environment) in English and French, in `docs/walkthroughs/`.
- AGENTS.md: every phase now needs an EN + FR walkthrough (decision 0007).

## 2026-12-15 (branch feat/docker-env)
- Phase 0: `compose.yaml` (gvenzl/oracle-xe:21 full image, bind mounts `oradata/`, `backups/`, `scripts/`), `.env.example`.
- Shell: `scripts/shell/env.sh` (shared variables, `sql_sysdba`, `attendre_base`), `00_preparer_hote.sh`, `01_creer_pdbs.sh`.
- SQL: `scripts/sql/00_cdb/00_supprimer_xepdb1.sql`, `01_creer_pdbs.sql`, `02_creer_tablespaces.sql`, `03_verifier_architecture.sql`.
- Tested on Rabii's machine: CDB XE (NOARCHIVELOG) with AGENCE_PDB + SERVICE_PDB open READ WRITE, scripts re-runnable, `SHUTDOWN`/`STARTUP MOUNT` keep the container alive, PDBs reopen after restart.
- Removed the `21-slim` image (Rabii's OK). Decision 0001 accepted; new decisions 0005 (drop XEPDB1) and 0006 (compose at root, file operations via docker exec).
- PLAN.md: phase 0 guesses replaced by verified facts; backups will be compressed because of disk space.

## 2026-12-15 (project setup)
- Initial setup: `AGENTS.md` (project brief + rules), `CLAUDE.md` (imports AGENTS.md), `.gitignore`.
- Added `docs/PLAN.md` (draft, waiting for review).
- Added the professor's brief to `docs/sujet/`.
- Second PDB service confirmed: Comptabilité.
- Decisions: 0001 Oracle 21c XE full image in Docker (proposed), 0002 decision/changelog format, 0003 feature-branch workflow, 0004 French deliverables + LaTeX report (accepted).
