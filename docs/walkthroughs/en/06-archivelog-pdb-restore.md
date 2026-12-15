# Walkthrough 06: ARCHIVELOG, hot backups and PDB-only restore (phase 6)

> French version: [`../fr/06-archivelog-restauration-pdb.md`](../fr/06-archivelog-restauration-pdb.md)
> Covers: *"hot backup, manual then RMAN"*, *"complete ARCHIVELOG restore with verification"* and the **Sujet 6 scenario**: lose the agency PDB while the Comptabilité PDB keeps working, restore only that PDB, manually then with RMAN.

---

## 1. Concepts

- **ARCHIVELOG**: every full redo log is copied to `/backups/arch` before being reused. Backup + all archives + online redo = every committed change can be replayed: **complete recovery, no loss**.
- **Hot backup**: taken while the database is open and used. The copied files are inconsistent; the redo generated during and after the copy repairs them at recovery time.
- **`BEGIN BACKUP`**: freezes the data file headers (so recovery knows where to start) and logs whole blocks on first change (protects against blocks copied while half-written).
- **PDB-level recovery**: a PDB's data files can be restored and recovered while the root and the other PDBs stay open. This is only possible in ARCHIVELOG.

---

## 2. The scripts, in order

| Step | Script | What happens |
|---|---|---|
| B | `20_passer_archivelog.sh` | Archive destination `/backups/arch`, `SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `ALTER DATABASE ARCHIVELOG`, `OPEN`, `ARCHIVE LOG LIST` |
| C1 | `21_sauvegarde_chaud_manuelle.sh` | In AGENCE_PDB: `BEGIN BACKUP` → `tar` of the 4 PDB data files (DB open) → `END BACKUP` → `ARCHIVE LOG CURRENT` |
| C2 | `22_sauvegarde_chaud_rman.sh` | `BACKUP AS COMPRESSED BACKUPSET PLUGGABLE DATABASE agence_pdb PLUS ARCHIVELOG` |
| C3 | `06_charge_continue.sh 600` | Continuous queries on SERVICE_PDB, one per second (second terminal) |
| C4 | `23_panne_pdb_agence.sh` | 3 bookings + log switch + marker, snapshot "just before the failure", `rm` of the AGENCE_PDB data files, `CLOSE ABORT`, reopen fails |
| C5 | `24_restauration_pdb_manuelle.sh` | Untar the 4 files, `RECOVER AUTOMATIC DATAFILE 20,21,22,26`, open the PDB, run the checks |
| C6 | `25_restauration_pdb_rman.sh` | `RESTORE PLUGGABLE DATABASE agence_pdb; RECOVER PLUGGABLE DATABASE agence_pdb;` open, run the checks |
| C7 | `26_verifier_restauration_pdb.sh` | Called by C5 and C6 (can be run alone) |

```bash
./scripts/shell/20_passer_archivelog.sh
./scripts/shell/21_sauvegarde_chaud_manuelle.sh
./scripts/shell/22_sauvegarde_chaud_rman.sh
# terminal 2:
./scripts/shell/06_charge_continue.sh 600
# terminal 1:
./scripts/shell/23_panne_pdb_agence.sh
./scripts/shell/24_restauration_pdb_manuelle.sh
./scripts/shell/23_panne_pdb_agence.sh
./scripts/shell/25_restauration_pdb_rman.sh
```

Measured: manual hot backup 82 MB in 16 s; RMAN hot backup 92 MB in 23 s; manual restore 7 s; RMAN restore 20 s.

---

## 3. What you see

**Failure (C4)**, while terminal 2 keeps printing `SERVICE_PDB OK` lines:

```
>> 4. Fermeture brutale de la PDB et tentative de réouverture
ORA-01157: cannot identify/lock data file 26 - see DBWR trace file
ORA-01110: data file 26: '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
PDB$SEED     READ ONLY
AGENCE_PDB   MOUNTED
SERVICE_PDB  READ WRITE
```

Compare with phase 5: there, the whole CDB stayed mounted. Here only AGENCE_PDB is down.

**RMAN restore (C6)**:

```
archived log file name=/backups/arch/arch_1_4_1252093080.arc thread=1 sequence=4
archived log file name=/backups/arch/arch_1_5_1252093080.arc thread=1 sequence=5
media recovery complete, elapsed time: 00:00:01
...
>> 3. Données comparées à la photographie d'avant la panne
>> Données identiques à la référence (7 tables comparées).
>> 4. Marqueurs présents : 2 (insérés APRÈS la sauvegarde : ils doivent être là)
>> 5. Continuité de SERVICE_PDB depuis le début de la charge continue
        52 15/12 19:42:12       15/12 19:43:13               1.3 OK : aucune interruption (écart <= 10 s)
```

---

## 4. Why each check matters

1. **`V$RECOVER_FILE` empty, files ONLINE**: Oracle itself agrees nothing is left to recover.
2. **Snapshot identical to the one taken *just before the failure*** (not at backup time, as in phase 5): proves *nothing* was lost, including the 3 bookings made after the backup.
3. **Markers present**: one marker was archived, the last one was only in the online redo log. Both are back, so recovery used the archives **and** the online redo.
4. **HEARTBEAT max gap ≤ 10 s**: SERVICE_PDB never stopped during the failure and the restore.

---

## 5. Pitfalls we hit

- Deleting files of an open PDB does nothing visible at first: Linux keeps deleted files readable while a process has them open. `CLOSE ABORT` releases them, and the reopen then fails. This confirmed the [GUESS] in the plan.
- The continuity check first looked at the last 15 minutes, which included the gap between two separate workload runs, and reported "INTERRUPTION". It now starts from the beginning of the current run (`backups/charge_debut.txt`).
- `v$archived_log` also lists the online redo logs that were archived in NOARCHIVELOG era entries; the listing filters on `/backups/arch/`.

---

## 6. Questions to be ready for (defence)

- *Why is ARCHIVELOG required to restore only one PDB?* The restored files are older than the rest of the CDB; only the redo since the backup can bring them to the same point. Without archives, that redo is gone.
- *What does `BEGIN BACKUP` do exactly?* Freezes the checkpoint in the file headers and logs full block images on first change, to handle fractured blocks.
- *Why `ARCHIVE LOG CURRENT` after `END BACKUP`?* So the redo covering the copy is in an archive, making the backup usable even if the online logs are lost.
- *Why doesn't RMAN need `BEGIN BACKUP`?* RMAN reads blocks through Oracle and re-reads any inconsistent block, so there are no fractured blocks.
- *Why not `RESETLOGS` here?* This is a complete recovery with the current control file; the CDB was never closed.
- *Manual vs RMAN?* Manual: you must know the file list, the order and the commands; easy to get wrong. RMAN: tracks backups and archives in the control file, picks what to restore, compresses, validates blocks.

---

## 7. Next phase

Phase 7: the LaTeX report in French.
