# Changelog

Dated log of changes to this repo, newest first. Decisions and their reasons are in `docs/decisions/`.

## 2026-12-16 (branch claude/awesome-keller-8ntria, presentation)
- `presentation/soutenance.pptx`: defence deck in French, 17 slides (13 main + 4 appendix), speaker notes with speaker and timing on each slide; built by `presentation/build.js` (pptxgenjs), terminal screenshots rendered by `presentation/captures.py` from the recorded run.
- `docs/soutenance.md` follows the slides (timing per slide, demo table, plan B on the appendix slides). Decision 0019. README and PLAN updated.

## 2026-12-16 (branch claude/awesome-keller-8ntria)
- **Simplification (decision 0018):** the 45-file layered structure (`scripts/shell` wrappers + `env.sh` helpers, `scripts/sql/*` sub-folders, `scripts/rman`, `demo/`, `.env`) is replaced by **22 flat, numbered scripts** in `scripts/` that show the real Oracle commands and run inside the container (`sqlplus / as sysdba @/scripts/…`, `rman target / @/scripts/…`, `/scripts/….sh`).
- Smaller schema: 5 tables, 3 220 generated rows (PAIEMENTS and RAPPORTS_MENSUELS removed); PL/SQL kept to what the brief asks for (function, procedures, explicit cursor, cursor FOR loop, 3 triggers, scheduler job); SERVICE_PDB reduced to one account and one table; verification by counts + `MARQUEUR` rows (`11_verifier.sql`) instead of ORA_HASH snapshots.
- `compose.yaml`: named volumes (`oradata`, `backups`) instead of bind mounts, demo password inline; `.env.example` removed. One-time `chown` of `/backups` documented.
- Manual PDB recovery now runs `RECOVER AUTOMATIC DATABASE` inside the PDB (no file numbers to look up).
- Docs: one step-by-step guide per language (`docs/walkthroughs/{fr,en}/guide.md`) replaces walkthroughs 00–08; `docs/soutenance.md` (defence run sheet) replaces `demo/DEMO.md`; `docs/sortie_reference.txt` = recorded output of a full run from an empty database (all steps OK).
- Report rewritten for the new scripts and re-measured numbers; PDF rebuilt. AGENTS.md, README.md, PLAN.md, .gitignore updated. Decisions 0006, 0009, 0012, 0013, 0014, 0017 superseded by 0018; 0010 and 0015 partly.

## 2026-12-15 (branch docs/rapport-page-titre)
- Report title page: Université Hassan 1er and ENSA Berrechid logos (`report/img/`), Génie Informatique, full names, supervisor Pr. Imane Sahmi, academic year; page header with full names. PDF rebuilt.

## 2026-12-15 (branch feat/demo)
- Phase 8: `demo/DEMO.md` (12 min outline), `demo/00_preparer_demo.sh`, `demo/01_demo.sh`, `demo/sql/01_demo_plsql.sql`, `demo/sortie_reference.txt` (recorded run, fallback).
- Decision 0017; PLAN.md updated to the final layout; final summary walkthrough 08 (EN + FR); README quick start.

## 2026-12-15 (branch feat/rapport)
- Report in French: `report/rapport.tex` (15 pages with title page and contents) and the built `report/rapport.pdf`; `report/build.sh` (XeLaTeX, two passes).
- Fonts bundled in `report/fonts/` with their OFL licences: Plus Jakarta Sans (titles), Inter (body).
- Decision 0016; PLAN.md phase table; walkthrough 07 (EN + FR).

## 2026-12-15 (branch feat/archivelog-pdb)
- Phase 6 (ARCHIVELOG, Sujet 6 scenario): `20_passer_archivelog.sh`, `21_sauvegarde_chaud_manuelle.sh`, `22_sauvegarde_chaud_rman.sh` + `rman/20_sauvegarde_chaud_pdb.rman`, `23_panne_pdb_agence.sh`, `24_restauration_pdb_manuelle.sh`, `25_restauration_pdb_rman.sh` + `rman/21_restauration_pdb.rman`, `26_verifier_restauration_pdb.sh`, `sql/90_verif/02_fichiers_pdb.sql`.
- Continuity check: window in seconds, measured from the start of the current workload run (`backups/charge_debut.txt`).
- Tested with the workload running: both PDB-only restores give data identical to the pre-failure snapshot, markers kept, SERVICE_PDB max gap 1.3 s.
- Decision 0015; PLAN.md phases B and C; walkthrough 06 (EN + FR).

## 2026-12-15 (branch feat/sauvegardes-froid)
- Phase 5 (NOARCHIVELOG): `10_sauvegarde_froid_manuelle.sh`, `11_sauvegarde_froid_rman.sh` + `rman/10_sauvegarde_froid.rman`, `12_panne_noarchivelog.sh`, `13_restauration_noarchivelog_manuelle.sh`, `14_restauration_noarchivelog_rman.sh` + `rman/11_restauration_noarchivelog.rman`.
- Verification tools: `sql/90_verif/00_etat_donnees.sql` (row count + ORA_HASH fingerprint per table), `01_lister_fichiers.sql`; `env.sh` helpers `sysdba_sql`, `rman_script`, `etat_donnees`, `comparer_etats`, `etat_pdbs`, `inserer_marqueur`, `compter_marqueurs`.
- Tested end to end: both restores give data identical to the backup snapshot, marker lost as expected.
- Decision 0014; PLAN.md phase A; walkthrough 05 (EN + FR).

## 2026-12-15 (branch feat/service-pdb)
- Phase 4: `scripts/sql/20_service/` (Comptabilité schema: SERVICE_APP, COMPTA_USER, COMPTES, ECRITURES, HEARTBEAT; one workload iteration; continuity check with LAG).
- Shell: `06_charge_continue.sh` (one iteration per second), `07_verifier_continuite.sh`, `08_creer_service.sh`. `.env.example`: `COMPTA_PASSWORD`.
- Tested: 8 s of workload, 7 heartbeats, max gap 1.2 s → OK.
- Decision 0013; PLAN.md section 3.2; walkthrough 04 (EN + FR).

## 2026-12-15 (branch feat/agence-plsql)
- Phase 3: `20_creer_package.sql` (PKG_AGENCE + table RAPPORTS_MENSUELS), `21_creer_triggers.sql` (4 triggers), `22_creer_job.sql` (daily scheduler job), `23_tester_plsql.sql` (19 tests as AGENCE_DEV, rolled back).
- `scripts/shell/05_creer_plsql.sh`; `env.sh`: new `sql_utilisateur` helper, `attendre_base` now starts the container if it is stopped (it used to wait forever after a reboot).
- `11_creer_roles.sql` also grants EXECUTE on AGENCE_APP packages to ROLE_AGENCE_DEV.
- Fix: `SET SERVEROUTPUT ON SIZE UNLIMITED -- comment` raised SP2-0158 (SQL*Plus does not allow a trailing comment on SET); comment moved to its own line in every script.
- Decision 0012; PLAN.md section 3.4; walkthrough 03 (EN + FR).

## 2026-12-15 (branch feat/agence-users)
- Phase 2: `scripts/sql/10_agence/10_creer_profils.sql` (PROF_ADMIN/DEV/LECTURE), `11_creer_roles.sql` (nested roles + object grants), `12_creer_utilisateurs.sql` (AGENCE_ADMIN/DEV/LECTEUR with quotas).
- `scripts/shell/03_creer_utilisateurs.sh` and `04_tester_securite.sh` (17 automated tests, all passing).
- `.env.example`: account passwords; `00_preparer_hote.sh` now adds new `.env.example` keys to an existing `.env`.
- Fix in all SQL scripts: `SET SERVEROUTPUT ON` again after `ALTER SESSION SET CONTAINER` (the DBMS_OUTPUT messages were silently lost).
- Decisions 0010 and 0011 (agent merges its own PRs for the remaining phases); PLAN.md section 3.3 updated; walkthrough 02 (EN + FR).

## 2026-12-15 (branch feat/agence-schema)
- Phase 1: `scripts/sql/10_agence/` with `00_creer_proprietaire.sql` (schema-only owner AGENCE_APP), `01_creer_tables.sql` (6 tables, constraints, indexes, comments), `02_generer_donnees.sql` (seeded generator: 50 destinations, 1 000 clients, 300 trips, 3 000 bookings, 3 365 payments), `03_verifier_donnees.sql` (counts + 5 consistency checks).
- `scripts/shell/02_creer_schema_agence.sh` runs the four scripts.
- Tested: all checks OK, re-run gives identical data, accents stored correctly (AL32UTF8).
- Decisions 0008 (schema-only owner) and 0009 (seeded generator); PLAN.md section 3.1 updated; walkthrough 01 (EN + FR).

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
