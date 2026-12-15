# Guide 02 : Utilisateurs, rôles, profils et quotas (phase 2)

> Version anglaise : [`../en/02-users-roles-profiles.md`](../en/02-users-roles-profiles.md)
> Répond à la consigne : *« Créer 3 profils d'utilisateurs (administrateur, développeur, lecture seule) avec rôles, quotas, profil de mots de passe et privilèges adaptés »*.

---

## 1. Les trois briques

| Notion | Ce qu'elle contrôle | Où |
|---|---|---|
| **Profil** | Règles de mot de passe (échecs de connexion, durée de vie, réutilisation, complexité) et limites de ressources (sessions, inactivité, durée de connexion) | `10_creer_profils.sql` |
| **Rôle** | Un ensemble nommé de privilèges. Les personnes reçoivent un rôle, jamais des privilèges directement. | `11_creer_roles.sql` |
| **Quota** | Espace qu'un utilisateur peut occuper dans un tablespace | `12_creer_utilisateurs.sql` |

```
ROLE_AGENCE_ADMIN ── gestion des utilisateurs/rôles/profils, dictionnaire (V$..., DBA_...)
   └─ ROLE_AGENCE_DEV ── INSERT/UPDATE/DELETE sur les tables métier, CREATE TABLE/VIEW/PROCEDURE/...
        └─ ROLE_AGENCE_LECTURE ── CREATE SESSION + SELECT sur toutes les tables de AGENCE_APP
```

Chaque rôle contient celui du dessous : modifier les droits de lecture s'applique automatiquement aux développeurs et aux administrateurs.

---

## 2. Les comptes

| Compte | Rôle | Profil | Quota sur `TS_AGENCE` |
|---|---|---|---|
| `AGENCE_ADMIN` | `ROLE_AGENCE_ADMIN` (+ peut attribuer les rôles DEV et LECTURE) | `PROF_ADMIN` | illimité |
| `AGENCE_DEV` | `ROLE_AGENCE_DEV` | `PROF_DEV` | 20 Mo |
| `AGENCE_LECTEUR` | `ROLE_AGENCE_LECTURE` | `PROF_LECTURE` | aucun |

### Détail des profils

| Limite | PROF_ADMIN | PROF_DEV | PROF_LECTURE |
|---|---|---|---|
| `FAILED_LOGIN_ATTEMPTS` (puis verrouillage 1 h) | 3 | 5 | 5 |
| `PASSWORD_LIFE_TIME` (jours) | 60 | 90 | 180 |
| `PASSWORD_GRACE_TIME` (jours) | 7 | 7 | par défaut |
| Réutilisation (`PASSWORD_REUSE_MAX` / `_TIME`) | 5 changements / 365 jours | 3 / 180 jours | par défaut |
| Fonction de complexité | `ORA12C_STRONG_VERIFY_FUNCTION` (≥ 9 car., 2 maj., 2 min., 2 chiffres, 2 spéciaux) | `ORA12C_VERIFY_FUNCTION` (≥ 8 car., une lettre et un chiffre) | `ORA12C_VERIFY_FUNCTION` |
| `SESSIONS_PER_USER` | 3 | 2 | 1 |
| `IDLE_TIME` (min) | 60 | 30 | 15 |
| `CONNECT_TIME` (min) | illimité | illimité | 240 |

Les limites de ressources ne s'appliquent que si le paramètre d'instance `RESOURCE_LIMIT = TRUE` (valeur par défaut depuis la 12.2 ; le script le force quand même).

### Points à savoir expliquer
- La table d'audit `RESERVATIONS_AUDIT` est **en lecture seule pour tout le monde**, développeurs compris : seul le trigger de la phase 3 y écrit.
- Les mots de passe viennent de `.env` (`AGENCE_ADMIN_PASSWORD`, ...). Ils sont vérifiés par la fonction de complexité **dès la création**, car le profil est indiqué dans le `CREATE USER` lui-même.
- Relancer le script ne redonne pas le mot de passe : les profils interdisent de réutiliser un mot de passe (`ORA-28007`).
- Les privilèges objet sont accordés dans une boucle sur les tables de `AGENCE_APP` : une nouvelle table est prise en compte en relançant le script.
- Les utilisateurs doivent préfixer les tables par le schéma : `SELECT * FROM agence_app.clients`.

---

## 3. Exécution

```bash
./scripts/shell/00_preparer_hote.sh       # ajoute les nouvelles variables de mot de passe à votre .env
./scripts/shell/03_creer_utilisateurs.sh  # profils, rôles, comptes + récapitulatif
./scripts/shell/04_tester_securite.sh     # 17 tests automatiques
```

Récapitulatif attendu :

```
USERNAME        PROFILE       ACCOUNT_STATUS  GRANTED_ROLE         QUOTA
AGENCE_ADMIN    PROF_ADMIN    OPEN            ROLE_AGENCE_ADMIN    ILLIMITÉ
AGENCE_DEV      PROF_DEV      OPEN            ROLE_AGENCE_DEV      20 Mo
AGENCE_LECTEUR  PROF_LECTURE  OPEN            ROLE_AGENCE_LECTURE  aucun
```

⚠️ Si vous relancez la phase 1 (`02_creer_schema_agence.sh`), les tables sont recréées et perdent leurs droits : relancez ensuite `03_creer_utilisateurs.sh`.

### Se connecter avec un des comptes

```bash
docker exec -it oracle-agence sqlplus agence_lecteur@//localhost:1521/agence_pdb
```

ou depuis DBeaver / SQL Developer sur l'hôte : hôte `localhost`, port `1521`, **nom de service** `agence_pdb`.

---

## 4. Les tests (`04_tester_securite.sh`)

Chaque test se connecte avec un compte, exécute du SQL et compare l'erreur Oracle obtenue avec celle attendue.

| # | Compte | Test | Attendu |
|---|---|---|---|
| 1 | lecteur | `SELECT` sur les réservations | OK |
| 2 | lecteur | `INSERT` dans les destinations | `ORA-01031` privilèges insuffisants |
| 3 | lecteur | `CREATE TABLE` | `ORA-01031` |
| 4 | lecteur | 2e session pendant qu'une est ouverte | `ORA-02391` limite SESSIONS_PER_USER dépassée |
| 5 | dev | `INSERT` dans les clients (annulé ensuite) | OK |
| 6 | dev | `DELETE` dans la table d'audit | `ORA-01031` |
| 7 | dev | `CREATE USER` | `ORA-01031` |
| 8 | dev | `CREATE TABLE` dans son schéma | OK |
| 9 | dev | insérer 30 Mo avec un quota de 20 Mo | `ORA-01536` quota dépassé |
| 10 | dev | suppression de la table de test | OK |
| 11 | admin | lecture de `V$DATAFILE` | OK |
| 12 | admin | créer un compte, lui donner un rôle, le supprimer | OK |
| 13 | SYSDBA | créer un compte avec le mot de passe `abc` | `ORA-28003` échec de vérification du mot de passe |
| 14-16 | compte jetable | 3 mauvais mots de passe | `ORA-01017` nom d'utilisateur/mot de passe invalide |
| 17 | compte jetable | bon mot de passe après 3 échecs | `ORA-28000` compte verrouillé |

Le test de verrouillage utilise un compte temporaire (`TEST_VERROU`, supprimé ensuite) pour ne jamais verrouiller les vrais comptes. Les tests ne laissent aucune trace.

---

## 5. Pièges rencontrés

- **Les messages DBMS_OUTPUT disparaissaient après `ALTER SESSION SET CONTAINER`.** Le tampon de sortie est propre à chaque conteneur : il faut refaire `SET SERVEROUTPUT ON` après le changement. Tous les scripts (phases 0 et 1 comprises) ont été corrigés.
- **SQL*Plus attend un ordre par ligne.** `INSERT ...; ROLLBACK;` sur une seule ligne donne `ORA-00933`.
- **`ORA12C_VERIFY_FUNCTION` refuse un mot de passe qui contient le nom d'utilisateur**, sans tenir compte de la casse (`Temp_Test2026` pour l'utilisateur `TEMP_TEST`).

---

## 6. Questions à préparer (soutenance)

- *Pourquoi donner les privilèges aux rôles plutôt qu'aux utilisateurs ?* Un seul endroit à modifier pour tous ceux qui ont le même métier ; facile à auditer (`DBA_ROLE_PRIVS`).
- *Pourquoi le développeur ne peut-il pas écrire dans la table d'audit ?* Un journal d'audit modifiable par ceux qu'il surveille ne prouve rien.
- *Quelle différence entre un profil et un rôle ?* Le profil limite *comment* un compte se connecte et son mot de passe ; le rôle dit *ce qu'il a le droit de faire*.
- *Pourquoi le compte lecture seule n'a-t-il pas de quota ?* Le quota sert à stocker des données dans un tablespace ; la lecture n'en demande pas.
- *À quoi sert `WITH ADMIN OPTION` ?* Il permet à l'administrateur de donner ces rôles à d'autres comptes.

---

## 7. Phase suivante

Phase 3 : automatisation PL/SQL (fonctions, procédures, triggers, curseurs) dans un package `PKG_AGENCE`.
