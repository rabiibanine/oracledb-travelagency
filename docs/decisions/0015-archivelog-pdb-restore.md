# 0015: ARCHIVELOG setup and PDB-only complete restore

- **Date:** 2026-12-15
- **Status:** Accepted — partly superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- **Archive destination** `/backups/arch` (bind-mounted `backups/`), not inside `oradata/`: the archives must survive the loss of the data files.
- **Manual hot backup** of AGENCE_PDB only: `ALTER DATABASE BEGIN BACKUP` run *inside* the PDB (puts only its files in backup mode), `tar` of its 4 data files, `END BACKUP`, then `ARCHIVE LOG CURRENT` so the redo covering the copy is archived. No control file copy: the current control file is intact in this scenario, so only data files are restored.
- **Manual recovery** with `RECOVER AUTOMATIC DATAFILE <ids>` from the root: `AUTOMATIC` lets SQL*Plus pick archives from `log_archive_dest_1` and then the online redo without prompting. File ids come from `V$DATAFILE` (`sql/90_verif/02_fichiers_pdb.sql`).
- **RMAN** `BACKUP ... PLUGGABLE DATABASE agence_pdb PLUS ARCHIVELOG` and `RESTORE` / `RECOVER PLUGGABLE DATABASE agence_pdb`: RMAN finds the newest backup and the needed archives by itself.
- **Failure simulation**: some post-backup changes are archived (log switch) and the last marker is only in the online redo, to show that a complete recovery uses both. Files are deleted while open, then `CLOSE ABORT` forces Oracle to notice (Linux keeps deleted open files readable).
- **Continuity check** now measures from the start of the current workload run (`backups/charge_debut.txt`, written by `06_charge_continue.sh`); the SQL takes seconds instead of minutes. Otherwise gaps between two separate runs were reported as interruptions.

## Consequences
The database stays in ARCHIVELOG from now on. Archives accumulate in `backups/arch`; delete old ones with RMAN (`DELETE ARCHIVELOG ALL COMPLETED BEFORE ...`) if disk runs low.
