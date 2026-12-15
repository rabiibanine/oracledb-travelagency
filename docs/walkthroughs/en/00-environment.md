# Walkthrough 00: Project setup and Oracle environment (phase 0)

> French version: [`../fr/00-environnement.md`](../fr/00-environnement.md)
> PRs covered: #1 (project setup) and #2 (Docker environment and PDBs).

This walkthrough explains what exists in the repo after phase 0, how to run it from scratch, what you should see, and why things were done this way. Read it together with [`docs/PLAN.md`](../../PLAN.md).

---

## 1. Key concepts in two minutes

- **CDB (container database)**: one Oracle instance (memory and processes) plus the shared files: control files, redo logs, the `SYSTEM`/`SYSAUX`/`UNDO` of the root container (`CDB$ROOT`). Ours is called `XE`.
- **PDB (pluggable database)**: a self-contained database "plugged" into the CDB, with its own data files, users and schemas. It can be opened, closed, backed up and restored **independently** of the other PDBs. That is the whole point of Sujet 6: we lose one PDB's files, and the other PDB keeps running.
- **`PDB$SEED`**: a read-only template that Oracle copies to create a new PDB.
- **Tablespace / data file**: a tablespace is a logical storage area; it is stored in one or more data files (`.dbf`) on disk. Each of our PDBs gets an application tablespace (`TS_AGENCE`, `TS_SERVICE`).
- **NOARCHIVELOG vs ARCHIVELOG**: by default (NOARCHIVELOG), filled redo logs are overwritten, so you can only restore to the moment of the last backup. In ARCHIVELOG mode, every filled redo log is copied (archived) first, so you can replay all changes since the backup ("complete recovery"). XE starts in NOARCHIVELOG; we switch later (phase B of the plan).

```
            CDB XE (Oracle 21c XE, Docker container "oracle-agence")
 ┌─────────────────────────────────────────────────────────────┐
 │ CDB$ROOT: SYSTEM, SYSAUX, UNDO, redo logs, control files      │
 ├──────────────────────────────┬──────────────────────────────┤
 │ AGENCE_PDB                   │ SERVICE_PDB (Comptabilité)   │
 │  tablespace TS_AGENCE        │  tablespace TS_SERVICE       │
 │  ← its files get "lost"      │  ← must stay OPEN            │
 └──────────────────────────────┴──────────────────────────────┘
```

---

## 2. What is in the repo

| Path | Role |
|---|---|
| `AGENTS.md` / `CLAUDE.md` | Project brief and rules for AI agents and humans. `CLAUDE.md` only contains `@AGENTS.md` (Claude Code reads CLAUDE.md and follows the import). |
| `docs/PLAN.md` | The full plan. `[GUESS]` = not yet confirmed, `[VERIFIED]` = checked on Rabii's machine. |
| `docs/decisions/` | One file per decision, with the reason (ADR). Read these before changing direction. |
| `CHANGELOG.md` | Dated log of what changed. |
| `docs/walkthroughs/{en,fr}/` | These walkthroughs, one per phase, in both languages. |
| `docs/sujet/` | The professor's brief (images). |
| `compose.yaml` | Starts Oracle 21c XE (image `gvenzl/oracle-xe:21`) with 3 bind mounts. |
| `.env.example` | Template for `.env`: demo passwords, container name, port. `.env` itself is gitignored. |
| `scripts/shell/env.sh` | Shared variables and helper functions, sourced by every shell script. |
| `scripts/shell/00_preparer_hote.sh` | Creates `oradata/`, `backups/{froid,chaud,rman,arch}` and `.env`. |
| `scripts/shell/01_creer_pdbs.sh` | Waits for the database, then runs the 4 SQL scripts below. |
| `scripts/sql/00_cdb/00_supprimer_xepdb1.sql` | Drops the unused default PDB `XEPDB1`. |
| `scripts/sql/00_cdb/01_creer_pdbs.sql` | Creates `AGENCE_PDB` and `SERVICE_PDB` from `PDB$SEED`, opens them, saves their state. |
| `scripts/sql/00_cdb/02_creer_tablespaces.sql` | Creates `TS_AGENCE` and `TS_SERVICE` and makes them the default tablespace of each PDB. |
| `scripts/sql/00_cdb/03_verifier_architecture.sql` | Prints the log mode, PDBs, data files, control files and redo logs (useful for the report). |

### The three bind mounts in `compose.yaml`

| Host folder | Container folder | Why |
|---|---|---|
| `./oradata` | `/opt/oracle/oradata` | The database files. Visible from the host, so we can show them in the demo. |
| `./backups` | `/backups` | All backups and archived logs, **outside** `oradata`, so they survive the simulated failure. |
| `./scripts` | `/scripts` (read-only) | Lets SQL*Plus and RMAN inside the container run our scripts directly. |

### Helpers in `env.sh`

- `sql_sysdba <script> [args]`: runs `scripts/<script>` with `sqlplus / as sysdba` inside the container. No password is needed: inside the container, the `oracle` OS user is trusted (OS authentication).
- `attendre_base`: waits until the CDB **and** every PDB are `READ WRITE`. The full image has no Docker health check, so it asks Oracle directly.

---

## 3. Run it from scratch

Prerequisites: Docker with Compose, about 8 GB free (image ~4.5 GB + database ~3.5 GB).

```bash
git clone git@github.com:rabiibanine/oracledb-travelagency.git
cd oracledb-travelagency
./scripts/shell/00_preparer_hote.sh    # folders + .env (demo passwords)
docker compose up -d                   # first start: pulls the image, then 1-2 min to open the database
./scripts/shell/01_creer_pdbs.sh       # drops XEPDB1, creates the two PDBs and tablespaces
```

### Expected output of `01_creer_pdbs.sh` (end)

```
NAME   LOG_MODE      OPEN_MODE
XE     NOARCHIVELOG  READ WRITE

CON_ID PDB          OPEN_MODE
     2 PDB$SEED     READ ONLY
     4 AGENCE_PDB   READ WRITE
     5 SERVICE_PDB  READ WRITE

PDB          TABLESPACE  NAME                                               MO
CDB$ROOT     SYSTEM      /opt/oracle/oradata/XE/system01.dbf               875
...
AGENCE_PDB   TS_AGENCE   /opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf  100
SERVICE_PDB  TS_SERVICE  /opt/oracle/oradata/XE/SERVICE_PDB/ts_service01.dbf 50
```

Running it a second time is safe: it prints `déjà présente : ignorée` and changes nothing.

### Useful commands

```bash
docker exec -it oracle-agence sqlplus / as sysdba        # SQL*Plus console as SYSDBA
docker exec -it oracle-agence rman target /              # RMAN console
docker logs -f oracle-agence                             # alert log / startup messages
docker compose stop                                      # stop cleanly (database is shut down)
```

Inside SQL*Plus:

```sql
SHOW PDBS                                   -- list the PDBs and their state
ALTER SESSION SET CONTAINER = AGENCE_PDB;   -- "move into" a PDB
SHOW CON_NAME                               -- which container am I in?
```

---

## 4. Why it was done this way (decisions)

| Decision | Short reason |
|---|---|
| [0001](../../decisions/0001-oracle-xe-21-full-docker.md) Full `gvenzl/oracle-xe:21` image | The `21-slim` image has **no `rman` binary** (checked inside the image), and RMAN is required. |
| [0002](../../decisions/0002-decision-log-format.md) Decisions + changelog | So anyone (or any AI session) can see why things were done. |
| [0003](../../decisions/0003-feature-branch-workflow.md) Feature branches | No direct commits to `main`; Rabii reviews, then a PR is opened and Rabii merges. |
| [0004](../../decisions/0004-french-latex-report.md) French + LaTeX | Report and script comments in French; LaTeX with Plus Jakarta Sans (titles) and Inter (text). |
| [0005](../../decisions/0005-drop-xepdb1.md) Drop `XEPDB1` | Unused, and it saves ~650 MB on disk and in every full backup. |
| [0006](../../decisions/0006-compose-root-and-docker-exec.md) Compose at root, `docker exec` | `.env` is read from the repo root; files in `oradata/` belong to uid 54321, so copies/deletes run inside the container (no sudo). |

---

## 5. Things we checked (and pitfalls found)

- `SHUTDOWN IMMEDIATE` inside SQL*Plus **does not stop the container**, and `STARTUP MOUNT` works. This matters for cold backups and RMAN, which need the database closed or mounted.
- After a restart, both PDBs reopen on their own, thanks to `ALTER PLUGGABLE DATABASE ... SAVE STATE`.
- The CDB opens a few seconds **before** the PDBs. That is why `attendre_base` checks `V$PDBS` too.
- Pitfall: when a query fails, SQL*Plus prints the query text back. Our first version of `attendre_base` searched for the word `PRET` and found it in the echoed query, so it said "ready" too early. It now requires a line that is exactly `PRET` (`grep -x`).
- `ls oradata/XE` from the host gives "permission denied": this is expected (files belong to the container's `oracle` user). Use `docker exec oracle-agence ls -l /opt/oracle/oradata/XE`.

---

## 6. Questions to be ready for (defence)

- *Why two PDBs in one CDB instead of two databases?* Shared instance and memory, but independent files: one PDB can be restored while the other stays open.
- *Why are the backups outside `oradata`?* A backup stored next to the files it protects is lost with them.
- *Why does each PDB have its own folder?* `FILE_NAME_CONVERT` places each PDB's files in a dedicated folder, so the failure (and the restore) targets exactly one PDB.

---

## 7. Next phase

Phase 1: the `AGENCE_APP` schema (clients, destinations, trips, bookings, payments) and a PL/SQL generator for more than 1 000 rows. See section 3.1 of the plan.
