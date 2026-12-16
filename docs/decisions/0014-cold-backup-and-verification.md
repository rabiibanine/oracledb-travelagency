# 0014: Cold backups compressed, full-CDB restore in NOARCHIVELOG, snapshot + marker verification

- **Date:** 2026-12-15
- **Status:** Superseded by 0018 (2026-12-16)
- **Decided by:** agent

## Decision
- **Manual cold backup** = `tar -czP` of every file listed by `V$DATAFILE`, `V$CONTROLFILE`, `V$LOGFILE` plus SPFILE and password file (real paths in `oradata/dbconfig`, since `$ORACLE_HOME/dbs` only holds symlinks in the gvenzl image). Compressed because disk is limited: 3.5 GB → 513 MB.
- **RMAN cold backup** = `BACKUP AS COMPRESSED BACKUPSET DATABASE` in MOUNT state (required in NOARCHIVELOG), plus control file and SPFILE backups with fixed names, so the restore script does not need a catalog or a DBID. Control file autobackups go to `/backups/rman/autobackup` instead of `$ORACLE_HOME/dbs` (inside the container).
- **NOARCHIVELOG restore = whole CDB**, manually and with RMAN (`RESTORE CONTROLFILE`, `RESTORE DATABASE`, `RECOVER DATABASE NOREDO`, `OPEN RESETLOGS`). A PDB-only restore is impossible in this mode: its files would be older than the rest and there are no archived logs to bring them forward.
- **Verification**: a snapshot (row count + `ORA_HASH` fingerprint of every column, per table) is taken at backup time and compared with `diff` after the restore; a `MARQUEUR` client inserted after the backup shows what is lost (NOARCHIVELOG) or replayed (ARCHIVELOG, phase 6).
- **Failure in NOARCHIVELOG** is simulated with `SHUTDOWN ABORT` + deleting the files: observed result, the whole CDB stays MOUNTED (`ORA-01157`), because crash recovery needs every file. Good illustration of why NOARCHIVELOG is not suitable for production.

## Consequences
Backup folders are created with mode 777 because the container (oracle user) and the host scripts both write there.
