# Walkthrough 03: PL/SQL automation (phase 3)

> French version: [`../fr/03-automatisation-plsql.md`](../fr/03-automatisation-plsql.md)
> Covers the mandatory item: *"automate processes through functions / procedures / triggers / cursors"*.

---

## 1. What was built

| Kind | Name | What it does |
|---|---|---|
| Function | `pkg_agence.f_prix_total(voyage, places, client)` | Price × seats, −5 % from 3 seats, −10 % if the client already has ≥ 3 confirmed bookings, total discount capped at 15 % |
| Function | `pkg_agence.f_places_disponibles(voyage)` | Seats left on a trip |
| Function | `pkg_agence.f_reste_a_payer(reservation)` | Amount still due |
| Procedure | `pkg_agence.p_creer_reservation(client, voyage, places, id OUT)` | Locks the trip row (`FOR UPDATE`), computes the price, inserts a pending booking |
| Procedure | `pkg_agence.p_enregistrer_paiement(reservation, montant, mode)` | Refuses overpayment; the booking becomes `CONFIRMEE` once fully paid |
| Procedure | `pkg_agence.p_annuler_reservation(reservation)` | Cancels; the seats go back to the trip (via trigger) |
| Cursor | `pkg_agence.p_expirer_reservations(7, n OUT)` | Explicit cursor `FOR UPDATE` + `WHERE CURRENT OF`: cancels pending, unpaid bookings whose trip leaves within 7 days |
| Cursor | `pkg_agence.p_rapport_mensuel(mois)` | Parameterised cursor `OPEN / FETCH / CLOSE`: revenue per destination for a month → table `RAPPORTS_MENSUELS` |
| Trigger | `TRG_RESA_CONTROLE` (before insert on bookings) | Refuses a departed trip (−20010) or too few seats (−20011); default amount |
| Trigger | `TRG_RESA_PLACES` (after insert / update of status, seats) | Keeps `VOYAGES.places_restantes` in sync |
| Trigger | `TRG_RESA_AUDIT` (after insert / update / delete) | Writes every change to `RESERVATIONS_AUDIT` with the real connected user |
| Trigger | `TRG_PAIEMENT_CONTROLE` (before insert on payments) | Refuses a payment on a cancelled booking (−20020) |
| Job | `JOB_EXPIRER_RESERVATIONS` | Every night at 02:00: expiry + current month report |

Business errors use `RAISE_APPLICATION_ERROR` with codes −20001 to −20030 (listed at the top of `20_creer_package.sql`).

### Why rules are in triggers *and* the workflow in a package
A developer can `INSERT` into `RESERVATIONS` directly (phase 2 gave them the right). Rules that must always hold are therefore triggers: they fire whatever the entry point. The package is the "normal" way to book, with discounts, locking and clean error messages.

### Mutating tables
A row trigger cannot query the table it is defined on (`ORA-04091`). Our triggers only read *other* tables (`VOYAGES`, `RESERVATIONS` from the payment trigger). The overpayment check needs the sum of payments, so it lives in the package.

---

## 2. Files and run

| File | Role |
|---|---|
| `scripts/sql/10_agence/20_creer_package.sql` | Table `RAPPORTS_MENSUELS` + package spec and body |
| `scripts/sql/10_agence/21_creer_triggers.sql` | The 4 triggers |
| `scripts/sql/10_agence/22_creer_job.sql` | The scheduler job |
| `scripts/sql/10_agence/23_tester_plsql.sql` | 19 tests, run as `AGENCE_DEV`, everything rolled back |
| `scripts/shell/05_creer_plsql.sh` | Runs all of the above + re-grants roles |

```bash
./scripts/shell/05_creer_plsql.sh
```

Expected end of output:

```
--- Fonctions
[OK]     f_prix_total sans remise = prix x 2
[OK]     f_prix_total remise groupe 5 % dès 3 places
[OK]     f_prix_total groupe + fidélité plafonné à 15 %
--- Réservation (procédure + triggers)
[OK]     Réservation créée en EN_ATTENTE
[OK]     Trigger : places du voyage diminuées de 2
[OK]     Trigger : ligne d'audit INSERT au nom de AGENCE_DEV
[OK]     Surréservation refusée (attendu -20011, obtenu -20011)
...
--- Curseurs
[OK]     p_expirer_reservations annule l'impayé proche du départ (6 annulée(s))
[OK]     p_expirer_reservations ne touche pas une réservation payée
[OK]     p_rapport_mensuel remplit RAPPORTS_MENSUELS (8 destinations)
---
Tous les tests PL/SQL sont passés.
```

### Try it by hand (as the developer)

```bash
docker exec -it oracle-agence sqlplus agence_dev@//localhost:1521/agence_pdb
```
```sql
SET SERVEROUTPUT ON
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;
VAR id NUMBER
EXEC pkg_agence.p_creer_reservation(11, 1, 2, :id)
PRINT id
SELECT pkg_agence.f_reste_a_payer(:id) FROM dual;
SELECT * FROM reservations_audit WHERE id_reservation = :id;
EXEC pkg_agence.p_rapport_mensuel(SYSDATE)
SELECT * FROM rapports_mensuels;
ROLLBACK;
```

---

## 3. Pitfalls we hit

- **The script hung forever**: Rabii's machine had rebooted, the container was stopped, and `attendre_base` waited for ever. It now starts the container itself.
- **`INSERTING` / `UPDATING` cannot be used inside an SQL statement** (`ORA-00920`): computed into a PL/SQL variable first.
- **`CREATE TRIGGER` with errors does not fail the script**: it only prints a warning, and the error shows up later as `ORA-04098 trigger is invalid`. The creation scripts now check `DBA_ERRORS` and stop.
- **SQL*Plus refuses a comment at the end of a `SET` line** (`SP2-0158`). Fixed in every script.

---

## 4. Questions to be ready for (defence)

- *Function vs procedure?* A function returns a value and can be used in SQL; a procedure performs an action and returns values through `OUT` parameters.
- *Why a package?* Groups related code, one grant (`EXECUTE`) for all of it, spec/body separation, compiled once.
- *Implicit vs explicit cursor?* Implicit: every `SELECT INTO` / DML. Explicit: declared, then `OPEN/FETCH/CLOSE` (report) or a cursor `FOR` loop; `FOR UPDATE` locks the selected rows and `WHERE CURRENT OF` updates the current row.
- *How do you prevent two people from booking the last seat at the same time?* `SELECT ... FOR UPDATE` on the trip row serialises bookings, and the `CHECK (places_restantes >= 0)` constraint is a last safety net.
- *Why does the audit use `SYS_CONTEXT('USERENV','SESSION_USER')`?* Triggers and the package run with the rights of their owner, so `CURRENT_USER` would be `AGENCE_APP`; `SESSION_USER` is always the account that actually logged in (the test checks it is `AGENCE_DEV`).

---

## 5. Next phase

Phase 4: the Comptabilité PDB (`SERVICE_PDB`) with its tables and the continuous workload that must keep running during the failure.
