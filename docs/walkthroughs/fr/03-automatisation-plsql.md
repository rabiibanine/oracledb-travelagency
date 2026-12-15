# Guide 03 : Automatisation PL/SQL (phase 3)

> Version anglaise : [`../en/03-plsql-automation.md`](../en/03-plsql-automation.md)
> Répond à la consigne : *« Automatiser des processus à travers des fonctions / procédures / triggers / curseurs »*.

---

## 1. Ce qui a été construit

| Type | Nom | Rôle |
|---|---|---|
| Fonction | `pkg_agence.f_prix_total(voyage, places, client)` | Prix × places, −5 % dès 3 places, −10 % si le client a déjà ≥ 3 réservations confirmées, remise totale plafonnée à 15 % |
| Fonction | `pkg_agence.f_places_disponibles(voyage)` | Places restantes d'un voyage |
| Fonction | `pkg_agence.f_reste_a_payer(reservation)` | Montant restant dû |
| Procédure | `pkg_agence.p_creer_reservation(client, voyage, places, id OUT)` | Verrouille la ligne du voyage (`FOR UPDATE`), calcule le prix, insère une réservation en attente |
| Procédure | `pkg_agence.p_enregistrer_paiement(reservation, montant, mode)` | Refuse le surpaiement ; la réservation passe `CONFIRMEE` une fois soldée |
| Procédure | `pkg_agence.p_annuler_reservation(reservation)` | Annule ; les places reviennent au voyage (par trigger) |
| Curseur | `pkg_agence.p_expirer_reservations(7, n OUT)` | Curseur explicite `FOR UPDATE` + `WHERE CURRENT OF` : annule les réservations en attente, impayées, dont le voyage part dans moins de 7 jours |
| Curseur | `pkg_agence.p_rapport_mensuel(mois)` | Curseur paramétré `OPEN / FETCH / CLOSE` : chiffre d'affaires par destination pour un mois → table `RAPPORTS_MENSUELS` |
| Trigger | `TRG_RESA_CONTROLE` (avant insertion d'une réservation) | Refuse un voyage parti (−20010) ou sans assez de places (−20011) ; montant par défaut |
| Trigger | `TRG_RESA_PLACES` (après insertion / modification du statut, des places) | Tient `VOYAGES.places_restantes` à jour |
| Trigger | `TRG_RESA_AUDIT` (après insertion / modification / suppression) | Écrit chaque modification dans `RESERVATIONS_AUDIT` avec l'utilisateur réellement connecté |
| Trigger | `TRG_PAIEMENT_CONTROLE` (avant insertion d'un paiement) | Refuse un paiement sur une réservation annulée (−20020) |
| Job | `JOB_EXPIRER_RESERVATIONS` | Chaque nuit à 2 h : expiration + rapport du mois en cours |

Les erreurs métier utilisent `RAISE_APPLICATION_ERROR` avec les codes −20001 à −20030 (liste en tête de `20_creer_package.sql`).

### Pourquoi les règles dans des triggers *et* le traitement dans un package
Un développeur peut faire un `INSERT` direct dans `RESERVATIONS` (la phase 2 lui en donne le droit). Les règles qui doivent toujours être respectées sont donc des triggers : ils se déclenchent quel que soit le point d'entrée. Le package est la manière « normale » de réserver, avec remises, verrouillage et messages d'erreur clairs.

### Tables en mutation
Un trigger de ligne ne peut pas interroger la table sur laquelle il est posé (`ORA-04091`). Nos triggers ne lisent que d'*autres* tables (`VOYAGES`, `RESERVATIONS` depuis le trigger de paiement). Le contrôle de surpaiement a besoin de la somme des paiements : il est donc dans le package.

---

## 2. Fichiers et exécution

| Fichier | Rôle |
|---|---|
| `scripts/sql/10_agence/20_creer_package.sql` | Table `RAPPORTS_MENSUELS` + spécification et corps du package |
| `scripts/sql/10_agence/21_creer_triggers.sql` | Les 4 triggers |
| `scripts/sql/10_agence/22_creer_job.sql` | Le job planifié |
| `scripts/sql/10_agence/23_tester_plsql.sql` | 19 tests, exécutés en `AGENCE_DEV`, tout est annulé à la fin |
| `scripts/shell/05_creer_plsql.sh` | Lance tout ce qui précède + redonne les droits aux rôles |

```bash
./scripts/shell/05_creer_plsql.sh
```

Fin de sortie attendue :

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

### Essayer à la main (en tant que développeur)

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

## 3. Pièges rencontrés

- **Le script restait bloqué indéfiniment** : la machine de Rabii avait redémarré, le conteneur était arrêté et `attendre_base` attendait sans fin. Il démarre maintenant le conteneur lui-même.
- **`INSERTING` / `UPDATING` ne s'utilisent pas dans un ordre SQL** (`ORA-00920`) : on calcule d'abord la valeur dans une variable PL/SQL.
- **Un `CREATE TRIGGER` avec erreurs ne fait pas échouer le script** : simple avertissement, et l'erreur n'apparaît que plus tard (`ORA-04098 trigger is invalid`). Les scripts de création vérifient maintenant `DBA_ERRORS` et s'arrêtent.
- **SQL*Plus refuse un commentaire en fin de ligne `SET`** (`SP2-0158`). Corrigé dans tous les scripts.

---

## 4. Questions à préparer (soutenance)

- *Fonction ou procédure ?* Une fonction renvoie une valeur et s'utilise en SQL ; une procédure réalise une action et renvoie des valeurs par des paramètres `OUT`.
- *Pourquoi un package ?* Regroupe le code lié, un seul droit (`EXECUTE`) pour tout, séparation spécification/corps, compilé une fois.
- *Curseur implicite ou explicite ?* Implicite : chaque `SELECT INTO` / DML. Explicite : déclaré puis `OPEN/FETCH/CLOSE` (rapport) ou boucle `FOR` ; `FOR UPDATE` verrouille les lignes lues et `WHERE CURRENT OF` modifie la ligne courante.
- *Comment empêcher deux personnes de réserver la dernière place en même temps ?* `SELECT ... FOR UPDATE` sur la ligne du voyage sérialise les réservations, et la contrainte `CHECK (places_restantes >= 0)` est un dernier filet de sécurité.
- *Pourquoi l'audit utilise `SYS_CONTEXT('USERENV','SESSION_USER')` ?* Les triggers et le package s'exécutent avec les droits de leur propriétaire, donc `CURRENT_USER` serait `AGENCE_APP` ; `SESSION_USER` est toujours le compte réellement connecté (le test vérifie que c'est `AGENCE_DEV`).

---

## 5. Phase suivante

Phase 4 : la PDB Comptabilité (`SERVICE_PDB`), ses tables et la charge continue qui doit tourner pendant la panne.
