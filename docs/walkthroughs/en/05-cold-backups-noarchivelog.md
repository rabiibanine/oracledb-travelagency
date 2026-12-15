# Walkthrough 05: Cold backups and NOARCHIVELOG restore (phase 5)

> French version: [`../fr/05-sauvegardes-froid-noarchivelog.md`](../fr/05-sauvegardes-froid-noarchivelog.md)
> Covers: *"a cold backup, manual then RMAN"* and *"a NOARCHIVELOG restore, with data verification"*.

---

## 1. Concepts

- **Cold backup**: taken while the database is **shut down cleanly**. All files are consistent (same SCN), so a plain copy is a valid backup. It is the only kind of backup possible in NOARCHIVELOG mode.
- **NOARCHIVELOG**: redo logs are overwritten in a loop, nothing is archived. After a loss, you can only go back to the **last full backup**. Everything done after it is lost.
- **What must be copied**: every data file (root, `PDB$SEED`, every PDB), the control files, the redo logs, the SPFILE and the password file. Temp files are not needed (Oracle recreates them).

---

## 2. The scripts, in order

| Step | Script | What happens |
|---|---|---|
| A1 | `10_sauvegarde_froid_manuelle.sh` | Snapshot of the data → file list from `V$DATAFILE`, `V$CONTROLFILE`, `V$LOGFILE` → `SHUTDOWN IMMEDIATE` → `tar -czP` of the 21 files into `backups/froid/manuel/cdb.tar.gz` → `STARTUP` |
| A2 | `11_sauvegarde_froid_rman.sh` | Snapshot → RMAN: `SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `BACKUP AS COMPRESSED BACKUPSET DATABASE`, control file + SPFILE backup → `OPEN` |
| A3 | `12_panne_noarchivelog.sh` | Inserts a **MARQUEUR** client (a change made after the backup) → `SHUTDOWN ABORT` → deletes the AGENCE_PDB data files → `STARTUP` fails |
| A4 | `13_restauration_noarchivelog_manuelle.sh` | `SHUTDOWN ABORT` → untar every file over the current ones → `STARTUP` → compare with the snapshot |
| A5 | `14_restauration_noarchivelog_rman.sh` | RMAN: `RESTORE CONTROLFILE`, `MOUNT`, `RESTORE DATABASE`, `RECOVER DATABASE NOREDO`, `OPEN RESETLOGS` → compare |

Run A3 again before A5 to have something to repair.

```bash
./scripts/shell/10_sauvegarde_froid_manuelle.sh
./scripts/shell/11_sauvegarde_froid_rman.sh
./scripts/shell/12_panne_noarchivelog.sh
./scripts/shell/13_restauration_noarchivelog_manuelle.sh
./scripts/shell/12_panne_noarchivelog.sh
./scripts/shell/14_restauration_noarchivelog_rman.sh
```

Measured on Rabii's machine: manual backup 513 MB in ~1.5 min, RMAN backup 552 MB in ~1.7 min, manual restore ~30 s, RMAN restore ~1.3 min.

---

## 3. What you see

**Failure (A3)**:

```
>> 4. Redémarrage
Database mounted.
ORA-01157: cannot identify/lock data file 20 - see DBWR trace file
ORA-01110: data file 20: '/opt/oracle/oradata/XE/AGENCE_PDB/system01.dbf'
PDB$SEED     MOUNTED
AGENCE_PDB   MOUNTED
SERVICE_PDB  MOUNTED
     FILE# ONLINE_ ERROR
        20 ONLINE  FILE NOT FOUND
        ...
```

Note: **the whole CDB stays mounted**, SERVICE_PDB included. After a `SHUTDOWN ABORT`, Oracle must do instance (crash) recovery, which needs every data file. This is a good argument for the defence: in NOARCHIVELOG, losing one PDB takes everything down.

**Restore (A4 / A5)**:

```
>> Données identiques à la référence (7 tables comparées).
>> Données identiques à la référence (3 tables comparées).
>> Marqueurs présents : 0 (attendu 0 : en NOARCHIVELOG, ce qui suit la sauvegarde est perdu)
```

---

## 4. How the verification works

- `sql/90_verif/00_etat_donnees.sql` takes a **snapshot**: for each table of a schema, the row count and a fingerprint (sum of `ORA_HASH` of all columns of every row). Two identical snapshots mean the same data, row for row.
- The snapshot is taken **at backup time** and compared with `diff` after the restore (`comparer_etats`).
- The **marker** is a client named `MARQUEUR` inserted after the backup. In NOARCHIVELOG it must disappear (0); in ARCHIVELOG (phase 6) it must survive.

---

## 5. Why the RMAN restore looks like this

1. `STARTUP NOMOUNT` + `RESTORE CONTROLFILE FROM '/backups/rman/froid/controlfile.bkp'`: the control file of the backup time; it knows where the RMAN pieces are.
2. `ALTER DATABASE MOUNT` + `RESTORE DATABASE`: every data file is rewritten from the pieces.
3. `RECOVER DATABASE NOREDO`: tells RMAN there is no redo to apply (none was archived).
4. `ALTER DATABASE OPEN RESETLOGS`: mandatory after restoring a control file; starts a new *incarnation* with fresh redo logs.
5. `ALTER PLUGGABLE DATABASE ALL OPEN`.

---

## 6. Pitfalls we hit

- The backup folders are created by the container's `oracle` user, but the host scripts write the snapshots there: `Permission denied`. Folders are now created with mode 777.
- `$ORACLE_HOME/dbs/spfileXE.ora` is a **symbolic link** in the gvenzl image; `tar` would only save the link. We copy the real files in `oradata/dbconfig/XE/`.
- RMAN's automatic control file backup went to `$ORACLE_HOME/dbs` by default, i.e. inside the container, not in `backups/`. Configured to `/backups/rman/autobackup/`.

---

## 7. Questions to be ready for (defence)

- *Why must the database be shut down for a cold backup?* Open files change all the time; only after a clean shutdown are they all consistent at the same SCN.
- *Why can't RMAN back up an open database in NOARCHIVELOG?* An open-database (hot) backup is inconsistent and needs archived redo to be repaired; without archives it would be useless.
- *Why restore the whole CDB and not only the agency PDB?* Its files would be older than the rest of the database, and without archived logs there is no way to bring them forward.
- *What does `RESETLOGS` do?* It resets the log sequence and creates a new incarnation; older backups belong to the previous incarnation.
- *What is lost?* Everything after the backup: here, the marker row.

---

## 8. Next phase

Phase 6: switch to ARCHIVELOG, hot backups (manual and RMAN) of AGENCE_PDB, and the Sujet 6 scenario: lose the agency PDB while Comptabilité keeps running, restore only that PDB, with no data loss.
