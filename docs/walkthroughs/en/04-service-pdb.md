# Walkthrough 04: The Comptabilité PDB and the continuous workload (phase 4)

> French version: [`../fr/04-pdb-service.md`](../fr/04-pdb-service.md)
> Covers the Sujet 6 requirement: *"create the two PDBs and run continuous queries on the second PDB"*.

---

## 1. Why this PDB exists

Sujet 6 asks us to lose the files of the agency PDB **while the second PDB stays active**. `SERVICE_PDB` plays the accounting department of the same company. During the failure and the restore, it keeps receiving queries, and we must be able to **prove** it never stopped.

---

## 2. What is in it

| Object | Role |
|---|---|
| `SERVICE_APP` | Schema-only owner (`NO AUTHENTICATION`), like `AGENCE_APP` |
| `COMPTA_USER` | Application account used by the workload (password `COMPTA_PASSWORD` in `.env`) |
| `COMPTES` | Simplified chart of accounts (20 accounts: bank, cash, suppliers, sales...) |
| `ECRITURES` | 2 000 generated accounting entries (debit or credit) |
| `HEARTBEAT` | One row per workload iteration: timestamp, number of entries, global balance |

---

## 3. The continuous workload

`scripts/shell/06_charge_continue.sh [seconds]` runs, every second:

1. a **new connection** as `COMPTA_USER` to the service `service_pdb`;
2. a **read**: `COUNT(*)` and `SUM(debit - credit)` over `ECRITURES`;
3. a **write**: a small cash entry in `ECRITURES`;
4. a `HEARTBEAT` row, then `COMMIT`;
5. one line on screen: `19:28:51  SERVICE_PDB OK  écritures=2001  solde=195786.46`.

If an iteration fails, it prints `ERREUR : ORA-xxxxx` and keeps going.

Afterwards, `scripts/shell/07_verifier_continuite.sh <minutes>` looks at the heartbeats of the last N minutes and computes the **largest gap** between two consecutive ones (analytic function `LAG`). A gap of 10 seconds or less means the service was never interrupted.

---

## 4. Run it

```bash
./scripts/shell/00_preparer_hote.sh          # adds COMPTA_PASSWORD to your .env
./scripts/shell/08_creer_service.sh          # schema + 2 000 entries (recreates the tables)
./scripts/shell/06_charge_continue.sh 60     # 60 s of workload (Ctrl+C to stop early)
./scripts/shell/07_verifier_continuite.sh 5  # check the last 5 minutes
```

Expected:

```
>> Charge continue sur SERVICE_PDB pendant 60s (Ctrl+C pour arrêter)
19:28:49  SERVICE_PDB OK  écritures=2000  solde=195771.06
19:28:51  SERVICE_PDB OK  écritures=2001  solde=195786.46
...
=== Continuité de SERVICE_PDB (HEARTBEAT) ===
BATTEMENTS PREMIER          DERNIER          ECART_MAX_S VERDICT
        59 15/12 19:28:49   15/12 19:29:49           1.2 OK : aucune interruption (écart <= 10 s)
```

In the demo, the workload runs in a **second terminal** for the whole failure + restore.

---

## 5. Pitfalls we hit

- `c_comptes.COUNT` (a PL/SQL collection method) cannot be used inside an SQL statement (`ORA-00984`): copied into a variable first. Same family of error as the local functions in phase 1.
- The first version of the loop treated any output containing `ORA-` as a success because of how `grep` was chained; it now checks for the `SERVICE_PDB OK` line explicitly.

---

## 6. Questions to be ready for (defence)

- *Why a new connection every second instead of one long session?* It shows the listener and the PDB service keep accepting new logins during the failure, and it prints a line live.
- *How do you prove the second PDB stayed up?* No `ERREUR` line on screen, and the largest gap between heartbeats stays around 1 s for the whole failure window.
- *Do both PDBs share anything that could break both?* Yes: the instance, redo logs, undo of the root, control files. That is why we only delete the agency PDB's **data files**, which belong to it alone.

---

## 7. Next phase

Phase 5: cold backups (manual, then RMAN) and the NOARCHIVELOG restore.
