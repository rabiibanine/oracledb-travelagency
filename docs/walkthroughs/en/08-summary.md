# Walkthrough 08: Project summary (read this first)

> French version: [`../fr/08-recapitulatif.md`](../fr/08-recapitulatif.md)
> One page to see the whole project, map each requirement of the brief to its proof, and know where to look next.

## 1. Requirements → where it is done → proof

| Requirement (brief) | Scripts | Proof | Guide |
|---|---|---|---|
| Dedicated PDB, ≥4 tables, ≥1 000 generated rows | `01_creer_pdbs.sh`, `02_creer_schema_agence.sh` | 6 tables, 7 715 rows, 5 consistency checks OK, identical on re-run | 00, 01 |
| 3 user profiles (admin, dev, read-only): roles, quotas, password profile, privileges | `03_creer_utilisateurs.sh` | `04_tester_securite.sh`: 17/17 tests OK | 02 |
| PL/SQL: functions, procedures, triggers, cursors | `05_creer_plsql.sh` | 19/19 PL/SQL tests OK | 03 |
| Second PDB + continuous queries | `08_creer_service.sh`, `06_charge_continue.sh` | HEARTBEAT, max gap measured by `07_verifier_continuite.sh` | 04 |
| Cold backup, manual then RMAN | `10_…`, `11_…` | 513 MB / 552 MB, whole CDB | 05 |
| NOARCHIVELOG restore + verification | `12_…`, `13_…`, `14_…` | Data identical to the backup snapshot; post-backup marker lost (expected) | 05 |
| Hot backup, manual then RMAN | `20_…`, `21_…`, `22_…` | `V$BACKUP` ACTIVE during the copy; RMAN `PLUS ARCHIVELOG` | 06 |
| Lose AGENCE_PDB while SERVICE_PDB stays active | `23_panne_pdb_agence.sh` | `ORA-01157`, AGENCE_PDB MOUNTED, SERVICE_PDB READ WRITE | 06 |
| Restore **only** AGENCE_PDB, manually then RMAN, complete restore | `24_…`, `25_…`, `26_…` | Data identical to the *pre-failure* snapshot, markers present, `V$RECOVER_FILE` empty, SERVICE_PDB max gap ~1 s | 06 |
| Failure-handling approach | report section 10 | 7-step approach + NOARCHIVELOG vs ARCHIVELOG table | 07 |
| 10-15 page report | `report/build.sh` | `report/rapport.pdf`, 15 pages, French | 07 |
| Commented scripts | `scripts/{sql,rman,shell}` | every script has a header (purpose, usage, result), French comments | all |
| 10-15 min defence with demo | `demo/` | `demo/DEMO.md` (12 min), `01_demo.sh`, recorded fallback run | this page |

## 2. Rebuild everything from zero

```bash
./scripts/shell/00_preparer_hote.sh && docker compose up -d
./scripts/shell/01_creer_pdbs.sh
./scripts/shell/02_creer_schema_agence.sh
./scripts/shell/03_creer_utilisateurs.sh && ./scripts/shell/04_tester_securite.sh
./scripts/shell/05_creer_plsql.sh
./scripts/shell/08_creer_service.sh
# Phase 5 needs NOARCHIVELOG (a new database is in NOARCHIVELOG):
./scripts/shell/10_sauvegarde_froid_manuelle.sh && ./scripts/shell/11_sauvegarde_froid_rman.sh
./scripts/shell/12_panne_noarchivelog.sh && ./scripts/shell/13_restauration_noarchivelog_manuelle.sh
./scripts/shell/12_panne_noarchivelog.sh && ./scripts/shell/14_restauration_noarchivelog_rman.sh
# Phase 6 (switches to ARCHIVELOG for good):
./scripts/shell/20_passer_archivelog.sh
./scripts/shell/21_sauvegarde_chaud_manuelle.sh && ./scripts/shell/22_sauvegarde_chaud_rman.sh
./scripts/shell/06_charge_continue.sh 900    # in a second terminal
./scripts/shell/23_panne_pdb_agence.sh && ./scripts/shell/24_restauration_pdb_manuelle.sh
./scripts/shell/23_panne_pdb_agence.sh && ./scripts/shell/25_restauration_pdb_rman.sh
```

Disk: image ~4.5 GB + database ~3.5 GB + backups ~1.3 GB. Delete `backups/froid` and `backups/rman/froid` after phase 5 if space is short.

## 3. The defence

See [`demo/DEMO.md`](../../../demo/DEMO.md): timed outline, who says what, and what to do if something fails. Rehearse with `DEMO_AUTO=1 ./demo/01_demo.sh` (no pauses).

## 4. Current state of Rabii's machine (15/12/2026)

- Container `oracle-agence`, database in **ARCHIVELOG**, both PDBs open.
- Fresh hot backups of AGENCE_PDB in `backups/chaud/manuel` and `backups/rman/chaud`; cold backups of phase 5 in `backups/froid` and `backups/rman/froid` (they belong to an older incarnation and are no longer needed).
- About 2.6 GB free on disk.

## 5. To do by you (not automatable)

- Read the walkthroughs 00 → 07 together (same content in both languages).
- Add your full names / group / teacher on the report's title page if required, then `./report/build.sh`.
- Rehearse the demo twice with a timer.

## 6. Where to find the "why"

- Decisions 0001 → 0017 in `docs/decisions/`.
- `CHANGELOG.md` for what changed when.
- Each guide's "Pitfalls" section for the problems we hit and how they were solved.
