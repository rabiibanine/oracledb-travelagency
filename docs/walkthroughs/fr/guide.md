# Guide pas à pas : tout le projet, de zéro à la soutenance

Ce guide se lit **dans l'ordre, avec un terminal ouvert**, en lançant chaque script au moment où on l'atteint.
Chaque étape explique le *pourquoi* avant le *comment*, montre les lignes importantes, la sortie réelle attendue et les questions probables du jury.
Version anglaise : [`../en/guide.md`](../en/guide.md) (même contenu).

Sommaire

0. [Ce que demande le professeur, et quel script y répond](#0-ce-que-demande-le-professeur-et-quel-script-y-répond)
1. [Les notions Oracle à connaître d'abord](#1-les-notions-oracle-à-connaître-dabord)
2. [Mettre en place l'environnement](#2-mettre-en-place-lenvironnement)
3. [Partie 1 : construire la base (scripts 01 à 07)](#3-partie-1--construire-la-base-scripts-01-à-07)
4. [Partie 2 : la deuxième PDB et les requêtes continues (08 à 11)](#4-partie-2--la-deuxième-pdb-et-les-requêtes-continues-08-à-11)
5. [Partie 3 : NOARCHIVELOG, sauvegardes à froid et restauration complète (20 à 24)](#5-partie-3--noarchivelog-sauvegardes-à-froid-et-restauration-complète-20-à-24)
6. [Partie 4 : ARCHIVELOG, sauvegardes à chaud et scénario du sujet 6 (30 à 35)](#6-partie-4--archivelog-sauvegardes-à-chaud-et-scénario-du-sujet-6-30-à-35)
7. [La démarche de gestion des pannes (point 6 du sujet)](#7-la-démarche-de-gestion-des-pannes-point-6-du-sujet)
8. [Questions probables du jury, avec réponses](#8-questions-probables-du-jury-avec-réponses)
9. [Dépannage et repartir de zéro](#9-dépannage-et-repartir-de-zéro)

---

## 0. Ce que demande le professeur, et quel script y répond

| Exigence (sujet) | Où |
|---|---|
| 1. Une PDB dédiée, ≥ 4 tables, ≥ 1 000 lignes générées par script | `01_creer_pdbs.sql`, `02_schema_agence.sql`, `03_donnees_agence.sql` (5 tables, 3 220 lignes) |
| 2. 3 profils d'utilisateurs (admin, dev, lecture seule) : rôles, quotas, profil de mots de passe, privilèges | `04_securite.sql`, prouvé par `05_tests_securite.sql` |
| 3. Automatisation : fonctions, procédures, triggers, curseurs | `06_plsql.sql`, montré par `07_tests_plsql.sql` |
| 4. Sauvegarde à froid + à chaud, manuelle puis RMAN | froid : `20` (manuelle), `21` (RMAN) · chaud : `31` (manuelle), `32` (RMAN) |
| 5. Restauration NOARCHIVELOG + restauration ARCHIVELOG complète, avec vérification | NOARCHIVELOG : `22` → `23` / `24` · ARCHIVELOG : `33` → `34` / `35` · vérification : `11_verifier.sql` |
| 6. Présenter la démarche de résolution de la panne | section 7 de ce guide, section 10 du rapport |
| Sujet 6 : deux PDB, requêtes continues sur la seconde | `08_service.sql`, `09_charge_continue.sh`, `10_continuite.sql` |
| Sujet 6 : perte des fichiers de la PDB agence pendant que l'autre reste active ; restaurer uniquement cette PDB, manuellement puis avec RMAN | `33_panne_agence.sh` → `34_restauration_pdb_manuelle.sh` / `35_restauration_pdb_rman.rman` |

Numérotation : `0x` = construction, `1x` = outils, `2x` = phase NOARCHIVELOG, `3x` = phase ARCHIVELOG.
Extension = outil : `.sql` → SQL*Plus, `.rman` → RMAN, `.sh` → bash (uniquement quand on copie ou supprime des fichiers, et pour la boucle de charge).

---

## 1. Les notions Oracle à connaître d'abord

À lire une fois ; toutes les étapes suivantes y renvoient.

### 1.1 Instance et base de données
- La **base** est un ensemble de **fichiers** sur disque.
- L'**instance** est la **mémoire** (SGA) + les **processus d'arrière-plan** (DBWR écrit les blocs de données, LGWR écrit le redo, ARCn archive, CKPT, SMON...) qui lisent et écrivent ces fichiers.
- `STARTUP` crée l'instance et lui rattache les fichiers ; `SHUTDOWN` l'arrête.

### 1.2 Les fichiers (où tout se trouve dans notre conteneur)
```
/opt/oracle/oradata/XE/                 ← volume Docker "oradata"
├── control01.ctl, control02.ctl        FICHIERS DE CONTRÔLE : la "table des matières" de la base
│                                       (liste des fichiers, SCN courant, historique des journaux, sauvegardes RMAN)
├── redo01.log, redo02.log              REDO LOGS EN LIGNE : journal de toutes les modifications, écrit en boucle
├── system01.dbf sysaux01.dbf undotbs01.dbf users01.dbf   fichiers de données de la RACINE (CDB$ROOT)
├── pdbseed/*.dbf                       fichiers de PDB$SEED (modèle, lecture seule)
├── AGENCE_PDB/*.dbf                    fichiers de AGENCE_PDB  ← ceux qu'on va "perdre"
└── SERVICE_PDB/*.dbf                   fichiers de SERVICE_PDB
/opt/oracle/oradata/dbconfig/XE/        SPFILE (paramètres de l'instance), orapwXE (fichier de mots de passe)
/backups/                               ← autre volume Docker "backups" : nos sauvegardes + les archives
```

### 1.3 CDB et PDB (architecture mutualisée, « multitenant »)
- La **CDB** (base conteneur, ici `XE`) est l'ensemble : **une** instance, **un** jeu de fichiers de contrôle et de redo logs.
- Elle contient des **conteneurs** : la racine `CDB$ROOT` (dictionnaire Oracle), le modèle `PDB$SEED`, et nos **PDB** (bases enfichables) : `AGENCE_PDB`, `SERVICE_PDB`.
- Chaque PDB a **ses propres fichiers de données** (son SYSTEM, SYSAUX, UNDO et notre tablespace) mais **partage** les fichiers de contrôle, les redo logs et l'instance avec les autres.
- Conséquence utilisée dans tout le projet : une PDB peut être **fermée** (`MOUNTED`) pendant que les autres restent `READ WRITE`, et ses fichiers peuvent être restaurés **seuls**.

### 1.4 Les états de démarrage
```
SHUTDOWN ──STARTUP NOMOUNT──▶ NOMOUNT ──MOUNT──▶ MOUNTED ──OPEN──▶ OPEN
            (instance seule :   (fichiers de        (fichiers de données
             lit le SPFILE)      contrôle lus)       ouverts : on travaille)
```
- `NOMOUNT` : pour restaurer un fichier de contrôle (on n'en a pas encore de valide).
- `MOUNT` : pour changer le mode ARCHIVELOG, sauvegarder avec RMAN en NOARCHIVELOG, restaurer toute la base.
- Modes d'arrêt : `IMMEDIATE` = propre (fichiers cohérents) ; `ABORT` = brutal, comme une coupure de courant (le démarrage suivant fait une *récupération d'instance*, automatiquement, à partir du redo).

### 1.5 SCN, redo, et ce que veut dire « récupérer »
- Chaque modification validée reçoit un **SCN** (System Change Number, un compteur croissant) et est écrite dans le **redo log** *avant* que le bloc de données soit écrit dans le fichier.
- Les redo logs sont réutilisés en boucle (ici seulement 2 groupes).
  - **NOARCHIVELOG** : quand un redo log est réutilisé, les anciennes modifications qu'il contenait sont **perdues**.
  - **ARCHIVELOG** : avant la réutilisation, le processus ARCn le **copie** dans un **fichier d'archive** (ici dans `/backups/arch`). Tout l'historique des modifications est conservé.
- **RESTAURER** (RESTORE) = remettre d'anciennes copies des fichiers depuis une sauvegarde.
- **RÉCUPÉRER** (RECOVER) = rejouer le redo (archives, puis redo en ligne) sur ces vieux fichiers pour les **ramener** au présent.
- **Récupération complète** = rejouer jusqu'au dernier COMMIT : **aucune perte**. Possible seulement en ARCHIVELOG.

### 1.6 Sauvegarde à froid / à chaud
- **À froid** : base arrêtée proprement, fichiers cohérents, on les copie. Il faut un arrêt. Seule possibilité en NOARCHIVELOG.
- **À chaud** : la base reste ouverte ; les fichiers changent pendant la copie, la copie est donc « floue ». Elle devient utilisable grâce au redo / aux archives rejoués à la récupération. Nécessite ARCHIVELOG.

### 1.7 RMAN
**R**ecovery **Man**ager, l'outil de sauvegarde d'Oracle. Il lit les blocs à travers Oracle (donc gère le chaud sans `BEGIN BACKUP`), compresse, vérifie les blocs, et **retient** chaque sauvegarde et chaque archive dans le fichier de contrôle : `RESTORE` / `RECOVER` trouvent seuls ce dont ils ont besoin.

---

## 2. Mettre en place l'environnement

### 2.1 Qui tourne où
- Oracle Database **21c Express Edition** (gratuite ; jusqu'à 3 PDB, 2 Go de RAM, 12 Go de données) dans **Docker**, image **`gvenzl/oracle-xe:21`**.
  Pas `21-slim` : elle **n'a pas `rman`** (décision 0001).
- `compose.yaml` (racine du dépôt) définit un conteneur `oracle-agence` avec :
  - le volume `oradata` → `/opt/oracle/oradata` (fichiers de la base),
  - le volume `backups` → `/backups` (sauvegardes + archives, pour qu'elles survivent à la « perte » des fichiers de données),
  - le dossier `./scripts` du dépôt → `/scripts` (lecture seule).
- **Toutes les commandes se lancent dans le conteneur**, avec l'utilisateur Linux `oracle`. `sqlplus / as sysdba` connecte en SYS **par le système** (l'utilisateur `oracle` est dans le groupe `dba`) : pas de mot de passe.

### 2.2 Premier démarrage (une seule fois)
```bash
docker compose up -d
docker logs -f oracle-agence        # attendre : DATABASE IS READY TO USE!  puis Ctrl+C
docker exec -u root oracle-agence chown oracle:oinstall /backups
```
Dernière ligne : un volume Docker neuf appartient à `root` ; Oracle (utilisateur `oracle`) doit pouvoir y écrire les sauvegardes.

### 2.3 Travailler dans le conteneur
```bash
docker exec -it oracle-agence bash                     # on est maintenant "oracle@...", dans le conteneur
sqlplus / as sysdba @/scripts/01_creer_pdbs.sql        # lancer un script SQL
rman target / @/scripts/21_sauvegarde_froid_rman.rman  # lancer un script RMAN
/scripts/20_sauvegarde_froid_manuelle.sh               # lancer un script shell
sqlplus / as sysdba                                    # SQL*Plus interactif (quitter avec EXIT)
```
Ou en une fois depuis l'hôte : `docker exec -it oracle-agence sqlplus / as sysdba @/scripts/01_creer_pdbs.sql`.

Deux habitudes SQL*Plus utilisées partout :
- `ALTER SESSION SET CONTAINER = agence_pdb;` déplace la session (SYS) dans une PDB. `CDB$ROOT` pour revenir.
- `WHENEVER SQLERROR EXIT SQL.SQLCODE` arrête le script à la première erreur. On le place **après** les `DROP` qui échouent normalement au premier lancement (`ORA-01918 user does not exist`, etc.).

> **Piège rencontré :** en SQL*Plus, jamais de `-- commentaire` après le `;` sur la même ligne. Le `;` n'est alors pas vu comme la fin de l'ordre, et des ordres sont fusionnés sans message.

---

## 3. Partie 1 : construire la base (scripts 01 à 07)

### Étape 01 : les deux PDB (`01_creer_pdbs.sql`)
**But :** une CDB avec exactement deux PDB utilisateur, chacune avec ses fichiers dans son propre dossier.

```sql
DROP PLUGGABLE DATABASE xepdb1 INCLUDING DATAFILES;      -- PDB par défaut de l'image : inutile, ~650 Mo
CREATE PLUGGABLE DATABASE agence_pdb
  ADMIN USER agence_pdbadmin IDENTIFIED BY "PdbAdmin_2026"
  FILE_NAME_CONVERT = ('/opt/oracle/oradata/XE/pdbseed/', '/opt/oracle/oradata/XE/AGENCE_PDB/');
ALTER PLUGGABLE DATABASE agence_pdb OPEN;
ALTER PLUGGABLE DATABASE agence_pdb SAVE STATE;          -- rouverte automatiquement au prochain STARTUP
ALTER SESSION SET CONTAINER = agence_pdb;
CREATE TABLESPACE ts_agence DATAFILE '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
  SIZE 100M AUTOEXTEND ON NEXT 20M MAXSIZE 1G;
ALTER DATABASE DEFAULT TABLESPACE ts_agence;
```
- Une PDB neuve est une **copie de `PDB$SEED`**. `FILE_NAME_CONVERT` dit où placer les copies : c'est ainsi que tous les fichiers de `AGENCE_PDB` se retrouvent dans `XE/AGENCE_PDB/`, ce qui rend la panne facile à simuler (`rm XE/AGENCE_PDB/*.dbf`).
- Un **tablespace** est un espace de stockage logique, fait d'un ou plusieurs fichiers de données. Chaque PDB en reçoit un pour ses données applicatives.

Lancer : `sqlplus / as sysdba @/scripts/01_creer_pdbs.sql`. La fin de la sortie montre l'architecture :
```
NAME      LOG_MODE     OPEN_MODE
XE        NOARCHIVELOG READ WRITE

CON_ID PDB          OPEN_MODE
     2 PDB$SEED     READ ONLY
     4 AGENCE_PDB   READ WRITE
     5 SERVICE_PDB  READ WRITE

PDB          TABLESPACE   FICHIER                                               MO
CDB$ROOT     SYSTEM       /opt/oracle/oradata/XE/system01.dbf                  875
...
AGENCE_PDB   SYSTEM       /opt/oracle/oradata/XE/AGENCE_PDB/system01.dbf       272
AGENCE_PDB   SYSAUX       /opt/oracle/oradata/XE/AGENCE_PDB/sysaux01.dbf       330
AGENCE_PDB   UNDOTBS1     /opt/oracle/oradata/XE/AGENCE_PDB/undotbs01.dbf       11
AGENCE_PDB   TS_AGENCE    /opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf    100
...
/opt/oracle/oradata/XE/control01.ctl  control02.ctl     ← partagés par tous
1 /opt/oracle/oradata/XE/redo01.log   2 .../redo02.log  ← partagés par tous
```
À retenir : la base démarre en **NOARCHIVELOG** (défaut de XE). Chaque PDB a 4 fichiers de données (+1 fichier temporaire).

*Questions :* Différence entre la CDB et une PDB ? Qu'est-ce qu'une PDB partage avec les autres ? (Instance, fichiers de contrôle, redo, dictionnaire de la racine.) Pourquoi supprimer XEPDB1 ? (Place disque, sauvegardes complètes plus petites.)

### Étape 02 : le schéma (`02_schema_agence.sql`)
**But :** les tables de l'application, possédées par un compte auquel personne ne peut se connecter.

```sql
CREATE USER agence_app NO AUTHENTICATION DEFAULT TABLESPACE ts_agence QUOTA UNLIMITED ON ts_agence;
GRANT CREATE TABLE, CREATE PROCEDURE, CREATE TRIGGER, CREATE JOB TO agence_app;
ALTER SESSION SET CURRENT_SCHEMA = agence_app;    -- le DBA crée les objets DANS ce schéma
```
- `NO AUTHENTICATION` = **compte « schema only »** (Oracle 18c+) : il possède les tables mais n'a pas de mot de passe. Les personnes utilisent leurs propres comptes (étape 04), aux droits limités : impossible de contourner les rôles en se connectant comme propriétaire (décision 0008).
- Le propriétaire reçoit ses privilèges **directement** (pas par un rôle) : les procédures et triggers s'exécutent avec les droits de leur propriétaire, et **les rôles sont ignorés dans le PL/SQL stocké**.

Le modèle :
```
DESTINATIONS 1──n VOYAGES 1──n RESERVATIONS n──1 CLIENTS
                               RESERVATIONS ──▶ RESERVATIONS_AUDIT (rempli par trigger, sans FK)
```
Contraintes à montrer : `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` (numérotation automatique), clés étrangères (`REFERENCES`), `CHECK (date_retour > date_depart)`, `CHECK (places_restantes BETWEEN 0 AND capacite)` (la base elle-même interdit la surréservation), `CHECK (statut IN (...))`, index sur les clés étrangères de `RESERVATIONS`.

Relancer 02 supprime `AGENCE_APP` avec `CASCADE` (tous ses objets) : relancer ensuite 03 → 06.

### Étape 03 : générer les données (`03_donnees_agence.sql`)
**But :** ≥ 1 000 lignes générées par script, cohérentes avec les règles métier.

- 20 destinations : de simples `INSERT`.
- Puis **un bloc PL/SQL** avec trois boucles `FOR` : 1 000 clients, 200 voyages, 2 000 réservations.
- `DBMS_RANDOM.SEED(2026)` : même graine → mêmes nombres « aléatoires » → mêmes données à chaque exécution.
- `hasard(a, b)` est une petite fonction locale qui renvoie un entier aléatoire dans `[a, b]`.
  Une fonction déclarée dans un bloc **ne peut pas être appelée dans un ordre SQL** : chaque valeur est donc d'abord mise dans une variable, puis l'`INSERT ... VALUES (v_nom, ...)` utilise les variables.
- Les dates sont relatives à `SYSDATE` : il y a des voyages passés et futurs, quel que soit le jour d'exécution.
- **Pas de surréservation, par construction :** la réservation `i` va sur le voyage `MOD(i, 200) + 1`, donc chaque voyage reçoit exactement 10 réservations de 1 à 4 places = 40 places au plus, et la plus petite capacité est 40.
- À la fin, un `UPDATE` calcule `places_restantes = capacite - places des réservations non annulées`.

Sortie attendue :
```
TABLE_NAME          LIGNES
DESTINATIONS            20
CLIENTS               1000
VOYAGES                200
RESERVATIONS          2000

STATUT             NB    MONTANT
ANNULEE           224    1412360
CONFIRMEE        1495    9957000
EN_ATTENTE        281    1911120
```

### Étape 04 : la sécurité (`04_securite.sql`)
**But :** 3 profils d'utilisateurs avec rôles, quotas, profil de mots de passe, privilèges.

Trois notions à ne pas confondre :
- **Profil** = règles de mot de passe + limites de ressources d'un compte.
- **Rôle** = un paquet nommé de privilèges.
- **Quota** = la place qu'un compte peut occuper dans un tablespace.

| | `PROF_ADMIN` | `PROF_DEV` | `PROF_LECTURE` |
|---|---|---|---|
| Échecs avant verrouillage | 3 (verrouillé 1 h) | 5 (verrouillé 1 h) | 5 |
| Durée de vie du mot de passe | 60 jours | 90 jours | 180 jours |
| Fonction de complexité | `ORA12C_STRONG_VERIFY_FUNCTION` (≥ 9 car., 2 maj., 2 min., 2 chiffres, 2 spéciaux) | `ORA12C_VERIFY_FUNCTION` (≥ 8 car., lettre + chiffre) | comme dev |
| Sessions simultanées | 3 | 2 | 1 |
| Inactivité max. | 60 min | 30 min | 15 min |

Les rôles sont **emboîtés** : `ROLE_AGENCE_LECTURE` ⊂ `ROLE_AGENCE_DEV` ⊂ `ROLE_AGENCE_ADMIN` (`GRANT role_agence_lecture TO role_agence_dev;`).
- LECTURE : `CREATE SESSION` + `SELECT` sur les 5 tables.
- DEV : + `INSERT/UPDATE/DELETE` sur les 4 tables métier (**pas** le journal d'audit) + `CREATE TABLE/VIEW/PROCEDURE/TRIGGER` dans son schéma (+ `EXECUTE` sur le package, donné à l'étape 06).
- ADMIN : + `CREATE/ALTER/DROP USER`, `CREATE ROLE`, `CREATE/ALTER PROFILE`, `SELECT ANY DICTIONARY` ; et il peut donner les rôles DEV/LECTURE à d'autres (`WITH ADMIN OPTION`).

Comptes : `AGENCE_ADMIN` (quota illimité), `AGENCE_DEV` (quota 20 Mo), `AGENCE_LECTEUR` (aucun quota : ne peut rien stocker).
Principe : **les privilèges vont aux rôles, les rôles vont aux personnes** — changer ce que font les développeurs = modifier un seul rôle.

Sortie attendue :
```
USERNAME        PROFILE       ACCOUNT_ST GRANTED_ROLE         QUOTA
AGENCE_ADMIN    PROF_ADMIN    OPEN       ROLE_AGENCE_ADMIN    illimité
AGENCE_DEV      PROF_DEV      OPEN       ROLE_AGENCE_DEV      20 Mo
AGENCE_LECTEUR  PROF_LECTURE  OPEN       ROLE_AGENCE_LECTURE  aucun
```
Les mots de passe de démonstration sont écrits dans les scripts exprès (projet scolaire ; à ne jamais faire en vrai).

### Étape 05 : prouver que la sécurité fonctionne (`05_tests_securite.sql`)
Le script se `CONNECT`e avec chaque compte et essaie des actions. **Une erreur `ORA-` attendue veut dire que la sécurité fonctionne.**

| Qui | Essaie | Résultat |
|---|---|---|
| lecteur | `SELECT` | autorisé (2000) |
| lecteur | `DELETE FROM clients` | `ORA-01031: insufficient privileges` |
| lecteur | `CREATE TABLE` | `ORA-01031` |
| dev | `UPDATE voyages` | autorisé (puis `ROLLBACK`) |
| dev | `DELETE FROM reservations_audit` | `ORA-01031` (l'audit est protégé) |
| dev | `CREATE USER` | `ORA-01031` |
| dev | remplir 30 Mo dans sa table | `ORA-01536: space quota exceeded for tablespace 'TS_AGENCE'` |
| admin | lire `V$DATAFILE`, créer/donner un rôle/supprimer un compte | autorisé |
| SYS | créer un compte avec le mot de passe `abc` et `PROF_DEV` | `ORA-28003: password verification ... failed` |
| compte jetable `PROF_ADMIN` | 3 mauvais mots de passe, puis le bon | `ORA-01017` ×3, puis `ORA-28000: The account is locked` |

La limite d'une session du profil lecture se montre à la main : deux terminaux, `sqlplus agence_lecteur/"Lecteur_2026"@localhost:1521/agence_pdb` dans chacun ; le second reçoit `ORA-02391: exceeded simultaneous SESSIONS_PER_USER limit`.

### Étape 06 : l'automatisation PL/SQL (`06_plsql.sql`)
**Package `PKG_AGENCE`** : une *spécification* (ce qui est visible, comme un fichier d'en-tête) et un *corps* (le code). Un seul `GRANT EXECUTE` sur le package donne accès à tout ce qu'il contient.

| Élément | Type | Ce qu'il montre |
|---|---|---|
| `f_prix_total` | **fonction** | renvoie une valeur ; `%TYPE` ; remises : −5 % dès 3 places, −10 % pour un client avec ≥ 3 réservations confirmées ; `NO_DATA_FOUND` → `RAISE_APPLICATION_ERROR(-20002, ...)` |
| `p_creer_reservation` | **procédure** | `SELECT ... FOR UPDATE` verrouille la ligne du voyage jusqu'au COMMIT (deux personnes ne peuvent pas prendre la dernière place en même temps) ; paramètre `OUT` ; `RETURNING ... INTO` |
| `p_annuler_reservation` | procédure | `SQL%ROWCOUNT` ; erreur métier −20030 |
| `p_expirer_reservations` | procédure + **curseur explicite** | `CURSOR ... FOR UPDATE`, `OPEN / FETCH / EXIT WHEN %NOTFOUND / CLOSE`, `UPDATE ... WHERE CURRENT OF` : annule les réservations en attente dont le voyage part dans 7 jours ou moins |
| `p_rapport_destinations` | procédure + **curseur en boucle FOR** | `FOR ligne IN (SELECT ...) LOOP` : Oracle ouvre/lit/ferme tout seul ; `DBMS_OUTPUT` |

**Triggers** sur `RESERVATIONS` (règles qui doivent tenir quel que soit l'auteur, même avec un `INSERT` direct) :
- `trg_resa_controle` — `BEFORE INSERT FOR EACH ROW` : lit le voyage ; parti → `-20010` ; pas assez de places → `-20011`.
- `trg_resa_places` — `AFTER INSERT OR UPDATE OF statut` : diminue `places_restantes` à la réservation, rend les places à l'annulation. `:NEW` / `:OLD` = la ligne après / avant.
- `trg_resa_audit` — `AFTER INSERT OR UPDATE OR DELETE` : écrit l'opération, l'ancien/nouveau statut et `SYS_CONTEXT('USERENV','SESSION_USER')` (le vrai compte connecté) dans `RESERVATIONS_AUDIT`.
- Aucun ne lit la table sur laquelle il est posé : cela provoquerait `ORA-04091` (table en mutation).

**Tâche planifiée** `JOB_EXPIRER_RESERVATIONS` : `DBMS_SCHEDULER.CREATE_JOB`, `repeat_interval => 'FREQ=DAILY;BYHOUR=2;BYMINUTE=0'` → appelle `p_expirer_reservations` chaque nuit à 2 h.

`SHOW ERRORS` après chaque objet affiche les erreurs de compilation (un `CREATE` avec erreurs ne donne qu'un avertissement). Attendu : `No errors.` partout, puis :
```
OBJECT_NAME          OBJECT_TYPE   STATUS
PKG_AGENCE           PACKAGE       VALID
PKG_AGENCE           PACKAGE BODY  VALID
TRG_RESA_AUDIT       TRIGGER       VALID
TRG_RESA_CONTROLE    TRIGGER       VALID
TRG_RESA_PLACES      TRIGGER       VALID
JOB_EXPIRER_RESERVATIONS   TRUE  17/12/2026 02:00
```

### Étape 07 : le PL/SQL en action (`07_tests_plsql.sql`)
Exécuté en **`AGENCE_DEV`** (prouve que le rôle DEV suffit). `COLUMN x NEW_VALUE voyage` range le résultat d'une requête dans une variable SQL*Plus `&voyage` ; `VARIABLE id NUMBER` + `:id` reçoit le paramètre `OUT`.
Ce qu'on voit (le numéro de voyage dépend des données) :
```
=== 2. PROCÉDURE p_creer_reservation : 2 places
ID 2001                                     ← nouvelle réservation
ID_VOYAGE PLACES_RESTANTES  2  12           ← il y en avait 14 : trigger trg_resa_places
=== 3. TRIGGER d'audit
2001 INSERT EN_ATTENTE AGENCE_DEV           ← trigger trg_resa_audit, vrai utilisateur
=== 4. 99 places → ORA-20011: Places insuffisantes : 12 disponible(s)
=== 5. voyage parti, INSERT direct → ORA-20010: Le voyage 6 est déjà parti
=== 6. annulation → places revenues à 14 ; 2e annulation → ORA-20030
=== 7. 20 réservation(s) en attente annulée(s)   ← curseur explicite
=== 8. Rio  82 réservations  745,970 MAD ...      ← curseur en boucle FOR
ROLLBACK
```
Tout se termine par `ROLLBACK` : les données ne changent pas.

---

## 4. Partie 2 : la deuxième PDB et les requêtes continues (08 à 11)

### Étape 08 : le service Comptabilité (`08_service.sql`)
Dans `SERVICE_PDB` : un compte `COMPTA` (compte classique avec mot de passe) qui possède une table `OPERATIONS(id_operation, lancement, horodatage, montant)`. Volontairement minuscule : son seul rôle est de **prouver que cette PDB continue de travailler** pendant que l'autre est en panne.

### Étape 09 : les requêtes continues (`09_charge_continue.sh`)
Dans un **deuxième terminal** : `docker exec -it oracle-agence /scripts/09_charge_continue.sh`
```bash
while true; do
  sqlplus -s -L compta/"Compta_2026"@localhost:1521/service_pdb <<EOF
INSERT INTO operations (lancement, montant) VALUES ($LANCEMENT, ...);
COMMIT;
SELECT TO_CHAR(SYSDATE,'HH24:MI:SS') || '  SERVICE_PDB OK  (' || COUNT(*) || ' opérations)' ...
EOF
  sleep 1
done
```
- Chaque seconde, une **nouvelle connexion** (par le listener, comme une vraie application), une écriture, une lecture. On prouve ainsi que le travail **et les nouvelles connexions** continuent pendant la panne.
- `<<EOF ... EOF` (un *heredoc*) envoie les lignes à `sqlplus` comme si on les tapait. `$LANCEMENT` = heure de début de ce lancement, pour que la vérification ne regarde que lui.
- Sortie : `19:54:12  SERVICE_PDB OK  (4 opérations)`, une ligne par seconde. Si SERVICE_PDB s'arrêtait, on verrait des lignes `ERREUR`.

### Étape 10 : prouver qu'il n'y a pas eu d'interruption (`10_continuite.sql`)
```sql
(horodatage - LAG(horodatage) OVER (ORDER BY id_operation)) * 86400 AS ecart_s
```
`LAG` = « valeur de la ligne précédente » (fonction analytique). Différence de deux `DATE` = des jours ; × 86 400 = des secondes. Le plus grand écart du dernier lancement doit être de quelques secondes :
```
OPERATIONS DEBUT     FIN       ECART_MAX_S VERDICT
        57 19:54:08  19:55:07            2 OK : aucune interruption
```

### Étape 11 : la « photo » de vérification (`11_verifier.sql`)
Utilisée avant chaque panne et après chaque restauration :
1. état des PDB (`READ WRITE` / `MOUNTED`), 2. `V$RECOVER_FILE` (fichiers à récupérer : doit être vide), 3. nombre de lignes des tables de l'agence, 4. les clients `MARQUEUR`.

**L'idée du marqueur :** les scripts de panne insèrent un client nommé `MARQUEUR` **après** la sauvegarde.
- Après restauration, marqueur **absent** → les modifications faites après la sauvegarde sont **perdues** (attendu en NOARCHIVELOG).
- Marqueur **présent** → la restauration a tout rejoué : **récupération complète** (attendu en ARCHIVELOG).

---

## 5. Partie 3 : NOARCHIVELOG, sauvegardes à froid et restauration complète (20 à 24)

La base est encore en **NOARCHIVELOG** (défaut). Lancer d'abord `sqlplus / as sysdba @/scripts/11_verifier.sql` et noter l'état (1000 clients, aucun marqueur).

### Étape 20 : sauvegarde à froid manuelle (`20_sauvegarde_froid_manuelle.sh`)
```bash
sqlplus -s / as sysdba <<'EOF'
SHUTDOWN IMMEDIATE
EOF
cd /
tar czf /backups/froid_manuelle/cdb.tar.gz opt/oracle/oradata/XE opt/oracle/oradata/dbconfig
sqlplus -s / as sysdba <<'EOF'
STARTUP
EOF
```
- `SHUTDOWN IMMEDIATE` → tous les fichiers sont cohérents (même SCN, rien en cours). C'est ce qui rend une simple copie valable.
- On copie **tout** : fichiers de données de tous les conteneurs, fichiers de contrôle, redo logs, SPFILE, fichier de mots de passe. En NOARCHIVELOG on ne peut restaurer la base **qu'en entier** (voir étape 22), donc la sauvegarde doit être entière.
- `tar czf` = une archive compressée (3,5 Go → ~510 Mo ; le disque est limité). `cd /` + chemins relatifs : à l'extraction (`cd /`), chaque fichier reprend sa place.
- `<<'EOF'` avec apostrophes : bash ne touche pas aux `$` (utile pour `v$pdbs`).
- ~1 min 15. La base est **arrêtée** pendant la copie : c'est le prix de la sauvegarde à froid.

### Étape 21 : sauvegarde à froid RMAN (`21_sauvegarde_froid_rman.rman`)
```
HOST 'mkdir -p /backups/rman_froid';           -- RMAN ne crée pas les dossiers
CONFIGURE CONTROLFILE AUTOBACKUP FORMAT FOR DEVICE TYPE DISK TO '/backups/rman_froid/autobackup_%F';
SHUTDOWN IMMEDIATE;
STARTUP MOUNT;                                  -- NOARCHIVELOG : RMAN ne sauvegarde qu'une base MONTÉE
BACKUP AS COMPRESSED BACKUPSET DATABASE FORMAT '/backups/rman_froid/db_%U';
BACKUP CURRENT CONTROLFILE FORMAT '/backups/rman_froid/controlfile.bkp' REUSE;
ALTER DATABASE OPEN;
```
- Lancer : `rman target / @/scripts/21_sauvegarde_froid_rman.rman` (`target /` = se connecter à la base locale en SYSDBA).
- `BACKUPSET` = format propre à RMAN (seulement les blocs utilisés, ici compressés). `%U` = nom de fichier unique.
- `AUTOBACKUP` : après chaque sauvegarde, RMAN sauvegarde aussi fichier de contrôle + SPFILE ; par défaut dans l'image Docker (`$ORACLE_HOME/dbs`), on le redirige donc vers `/backups`.
- Le fichier de contrôle est aussi sauvegardé sous un **nom fixe** : l'étape 24 le restaurera directement depuis là.

### Étape 22 : la panne en NOARCHIVELOG (`22_panne_noarchivelog.sh`)
1. Insertion d'un client `MARQUEUR` (une modification **après** la sauvegarde).
2. `SHUTDOWN ABORT` (arrêt brutal, comme un crash).
3. `rm -v /opt/oracle/oradata/XE/AGENCE_PDB/*.dbf` — la panne.
4. `STARTUP` :
```
Database mounted.
ORA-01157: cannot identify/lock data file 20 - see DBWR trace file
ORA-01110: data file 20: '/opt/oracle/oradata/XE/AGENCE_PDB/system01.dbf'
XE            MOUNTED
PDB$SEED      MOUNTED
AGENCE_PDB    MOUNTED
SERVICE_PDB   MOUNTED          ← la comptabilité est arrêtée aussi !
FILE# ERROR
   20 FILE NOT FOUND  (21, 22, 26 aussi)
```
**Pourquoi tout est arrêté :** après `SHUTDOWN ABORT`, ouvrir la base nécessite une *récupération d'instance*, qui a besoin de **tous** les fichiers de données. Les fichiers manquants d'une PDB bloquent toute la CDB.
**Pourquoi on ne peut pas restaurer seulement AGENCE_PDB ici :** ses fichiers restaurés seraient plus anciens (SCN plus petit) que le reste ; pour les ramener au présent il faudrait le redo depuis la sauvegarde, que le mode NOARCHIVELOG a écrasé. Donc : restaurer **toute la base à l'instant de la sauvegarde**.

### Étape 23 : restauration NOARCHIVELOG manuelle (`23_restauration_noarchivelog_manuelle.sh`)
```bash
SHUTDOWN ABORT
cd / && tar xzf /backups/froid_manuelle/cdb.tar.gz     # TOUS les fichiers : données, contrôle, redo, SPFILE
STARTUP
```
~20 s. Fichiers de contrôle, redo et fichiers de données venant tous du même arrêt propre, Oracle ouvre normalement. Puis `11_verifier.sql` :
```
AGENCE_PDB READ WRITE, SERVICE_PDB READ WRITE
CLIENTS 1000 ...
=== 4. Marqueurs ===
no rows selected          ← le marqueur est PERDU : tout ce qui suit la sauvegarde a disparu
```

### Étape 24 : restauration NOARCHIVELOG avec RMAN (`24_restauration_noarchivelog_rman.rman`)
Relancer d'abord l'étape 22 (nouvelle panne), puis :
```
SHUTDOWN ABORT;
STARTUP NOMOUNT;                                         -- instance seule
RESTORE CONTROLFILE FROM '/backups/rman_froid/controlfile.bkp';
ALTER DATABASE MOUNT;                                    -- le fichier de contrôle restauré connaît les pièces RMAN
RESTORE DATABASE;                                        -- tous les fichiers de données
RECOVER DATABASE NOREDO;                                 -- "n'applique aucun redo" : il n'y en a pas
ALTER DATABASE OPEN RESETLOGS;
ALTER PLUGGABLE DATABASE ALL OPEN;
```
- Pourquoi restaurer aussi le fichier de contrôle : l'actuel a avancé (SCN plus grand, numéro de journal plus récent) ; pour revenir à un état passé cohérent, fichier de contrôle et fichiers de données doivent venir du même instant.
- `RESETLOGS` est obligatoire après restauration d'un fichier de contrôle / récupération incomplète : il remet la séquence des redo à 1 et démarre une nouvelle **incarnation** de la base. Les anciennes sauvegardes et le redo appartiennent à l'incarnation précédente.
- Résultat : comme l'étape 23 — données à l'instant de la sauvegarde, marqueur perdu. ~1 min.

**Bilan de la phase NOARCHIVELOG :** la perte d'une PDB arrête toute la CDB ; on restaure tout ; on perd tout depuis la dernière sauvegarde. C'est la raison d'être du mode ARCHIVELOG.

---

## 6. Partie 4 : ARCHIVELOG, sauvegardes à chaud et scénario du sujet 6 (30 à 35)

### Étape 30 : passer en ARCHIVELOG (`30_passer_archivelog.sql`)
```sql
HOST mkdir -p /backups/arch
ALTER SYSTEM SET log_archive_dest_1 = 'LOCATION=/backups/arch' SCOPE = SPFILE;
SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;          -- possible seulement en MOUNT
ALTER DATABASE OPEN;
ARCHIVE LOG LIST
ALTER SYSTEM ARCHIVE LOG CURRENT;   -- bascule forcée : première archive
```
- `SCOPE = SPFILE` : le paramètre est écrit dans le SPFILE, pris en compte au prochain démarrage.
- Les archives vont dans `/backups/arch`, **un autre volume** que les fichiers de données : quand les fichiers de données sont perdus, les archives nécessaires pour les réparer doivent survivre.
```
Database log mode              Archive Mode
Automatic archival             Enabled
Archive destination            /backups/arch
-rw-rw---- 1 oracle oinstall 3885568 ... 1_1_1252180375.dbf     ← thread_séquence_idresetlogs
```
À partir de maintenant la base reste en ARCHIVELOG.

### Étape 31 : sauvegarde à chaud manuelle de AGENCE_PDB (`31_sauvegarde_chaud_manuelle.sh`)
```bash
sqlplus : ALTER SESSION SET CONTAINER = agence_pdb;
          ALTER DATABASE BEGIN BACKUP;                 -- seulement les fichiers de cette PDB
          SELECT file#, status FROM v$backup;          -- 20, 21, 22, 26 : ACTIVE
tar czf /backups/chaud_manuelle/agence_pdb.tar.gz opt/oracle/oradata/XE/AGENCE_PDB   # base OUVERTE
sqlplus : ALTER DATABASE END BACKUP;
          ALTER SESSION SET CONTAINER = CDB$ROOT;
          ALTER SYSTEM ARCHIVE LOG CURRENT;
```
- La base continue de travailler pendant que `tar` lit les fichiers : un bloc peut être à moitié écrit au moment de sa copie (« bloc fracturé »).
- `BEGIN BACKUP` **fige le SCN de point de contrôle dans l'en-tête des fichiers** (la récupération saura donc partir de là) et fait journaliser **des blocs entiers** dans le redo à leur première modification (un bloc fracturé pourra être reconstruit).
- `END BACKUP` revient à la normale. `ARCHIVE LOG CURRENT` garantit que le redo qui couvre la copie est dans une **archive** (la restauration en aura besoin).
- On ne copie que les fichiers de la PDB (~80 Mo, quelques secondes) : fichier de contrôle et redo ne sont pas perdus dans notre scénario, et la sauvegarde est *inutilisable sans les archives* — c'est normal pour une sauvegarde à chaud.

### Étape 32 : sauvegarde à chaud RMAN (`32_sauvegarde_chaud_rman.rman`)
```
BACKUP AS COMPRESSED BACKUPSET
  PLUGGABLE DATABASE agence_pdb FORMAT '/backups/rman_chaud/agence_%U'
  PLUS ARCHIVELOG FORMAT '/backups/rman_chaud/arch_%U';
```
- Base ouverte, pas de `BEGIN BACKUP` : RMAN lit les blocs à travers Oracle et relit tout bloc en cours de modification.
- `PLUS ARCHIVELOG` : archive le journal courant et sauvegarde aussi les archives : la sauvegarde se suffit à elle-même.
- Enregistrée dans le fichier de contrôle : `LIST BACKUP OF PLUGGABLE DATABASE agence_pdb SUMMARY;` l'affiche.

### Étape 33 : LA panne du sujet 6 (`33_panne_agence.sh`)
**Lancer d'abord la charge** dans le deuxième terminal (étape 09) et la laisser tourner jusqu'à la fin.
1. Insertion du `MARQUEUR` n°1, puis `ALTER SYSTEM ARCHIVE LOG CURRENT` → son redo est maintenant dans une **archive**.
2. Insertion du `MARQUEUR` n°2 → son redo n'est que dans le **redo en ligne**.
   Une récupération complète doit ramener les deux : la preuve qu'elle utilise les archives *et* le redo en ligne.
3. `11_verifier.sql` : l'état juste avant la panne (1002 clients, 2 marqueurs).
4. `rm -v /opt/oracle/oradata/XE/AGENCE_PDB/*.dbf` alors que la base est **ouverte**.
5. Surprise : rien ne se passe encore. **Sous Linux, un fichier supprimé reste lisible tant qu'un processus le garde ouvert**, et Oracle les a ouverts. On ferme donc la PDB comme un crash, `ALTER PLUGGABLE DATABASE agence_pdb CLOSE ABORT;`, et on tente de la rouvrir :
```
ORA-01157: cannot identify/lock data file 26 - see DBWR trace file
ORA-01110: data file 26: '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
PDB$SEED     READ ONLY
AGENCE_PDB   MOUNTED       ← en panne
SERVICE_PDB  READ WRITE    ← fonctionne toujours : regarder le deuxième terminal
```
Comparer avec l'étape 22 : ici une seule PDB est arrêtée. La différence n'est pas la panne, c'est le **mode** (et l'instance n'a jamais planté).

### Étape 34 : restauration manuelle de la seule AGENCE_PDB (`34_restauration_pdb_manuelle.sh`)
```bash
cd / && tar xzvf /backups/chaud_manuelle/agence_pdb.tar.gz      # 1. RESTAURER : vieilles copies des 4 fichiers
sqlplus / as sysdba
ALTER SESSION SET CONTAINER = agence_pdb;
RECOVER AUTOMATIC DATABASE                                        # 2. RÉCUPÉRER : archives + redo en ligne
ALTER PLUGGABLE DATABASE agence_pdb OPEN;                         # 3. ouvrir
```
- Après `tar`, les fichiers sont « en retard » : leur en-tête dit SCN = instant de la sauvegarde. `V$RECOVER_FILE` les liste.
- `RECOVER DATABASE` lancé **dans la PDB** ne récupère que les fichiers de cette PDB. `AUTOMATIC` = SQL*Plus prend lui-même chaque archive dans `log_archive_dest_1`, puis le redo en ligne, sans rien demander.
- `Media recovery complete.` puis la PDB s'ouvre. Quelques secondes. La racine et SERVICE_PDB n'ont jamais été touchées.
Ensuite `11_verifier.sql` et `10_continuite.sql` :
```
AGENCE_PDB READ WRITE ; V$RECOVER_FILE : no rows selected
CLIENTS 1002
 ID_CLIENT HEURE
      1001 19:54:12      ← revenu depuis l'ARCHIVE
      1002 19:54:14      ← revenu depuis le redo EN LIGNE
OPERATIONS ... ECART_MAX_S 2  OK : aucune interruption
```
Récupération complète : **rien n'est perdu**, et l'autre PDB ne s'est jamais arrêtée.

> Remarque qui peut tomber : après une restauration, les nouveaux numéros peuvent sauter (ex. 1002 → 1021). Les colonnes IDENTITY utilisent une séquence avec un **cache de 20** numéros en mémoire ; `CLOSE ABORT` a jeté les numéros en cache. Les trous sont normaux : les identifiants sont uniques, pas consécutifs.

### Étape 35 : restauration RMAN de la seule AGENCE_PDB (`35_restauration_pdb_rman.rman`)
Relancer la panne (étape 33), puis `rman target / @/scripts/35_restauration_pdb_rman.rman` :
```
RESTORE PLUGGABLE DATABASE agence_pdb;      -- RMAN choisit lui-même la dernière sauvegarde de la PDB
RECOVER PLUGGABLE DATABASE agence_pdb;      -- applique les archives nécessaires, puis le redo en ligne
ALTER PLUGGABLE DATABASE agence_pdb OPEN;
```
- Trois lignes : RMAN sait (grâce au fichier de contrôle) quelle sauvegarde est la plus récente et quelles archives sont nécessaires, sur disque ou dans ses propres sauvegardes.
- Pas de `RESETLOGS` : la récupération est **complète** et le fichier de contrôle courant est intact (seuls des fichiers de données ont été perdus).
- Vérifier de nouveau avec `11` et `10` : tous les marqueurs présents, écart de SERVICE_PDB ~2 s.

---

## 7. La démarche de gestion des pannes (point 6 du sujet)

Ce que l'on fait, dans l'ordre, et le lien avec les scripts :
1. **Détecter** — l'erreur (`ORA-01157`, `ORA-01110`), le journal d'alerte, `V$RECOVER_FILE` (quels fichiers, pourquoi), `V$DATAFILE`, `V$PDBS`.
2. **Délimiter** — quels fichiers, quel conteneur ? Ici seulement les fichiers de données de `AGENCE_PDB` ; la racine et `SERVICE_PDB` sont saines. Fichiers de contrôle et redo intacts.
3. **Isoler** — garder la PDB endommagée fermée (`CLOSE ABORT`), laisser le reste ouvert : les autres services continuent.
4. **Restaurer** — remettre les fichiers de la PDB depuis la dernière sauvegarde (`tar` / `RESTORE PLUGGABLE DATABASE`).
5. **Récupérer** — rejouer archives + redo en ligne (`RECOVER`) jusqu'au dernier COMMIT : récupération complète.
6. **Ouvrir et vérifier** — PDB `READ WRITE`, `V$RECOVER_FILE` vide, données et marqueurs revenus (`11`), l'autre service jamais interrompu (`10`).
7. **Tirer les leçons** — cause, durée d'indisponibilité, fréquence des sauvegardes ; et la leçon des deux phases :

| | NOARCHIVELOG | ARCHIVELOG |
|---|---|---|
| Qui tombe quand les fichiers de AGENCE_PDB sont perdus | toute la CDB | AGENCE_PDB seule |
| Ce qu'on restaure | toute la CDB | AGENCE_PDB seule |
| Données perdues | tout depuis la dernière sauvegarde | rien |
| La sauvegarde exige un arrêt | oui (à froid seulement) | non (à chaud) |
| Manuel ou RMAN | manuel : savoir quels fichiers, `BEGIN/END BACKUP`, archiver le bon journal | RMAN : suit sauvegardes et archives, 3 commandes, vérifie les blocs |

---

## 8. Questions probables du jury, avec réponses

- **Pourquoi faut-il être en ARCHIVELOG pour restaurer une seule PDB ?** Ses fichiers restaurés sont plus anciens que le reste de la CDB. Il faut les ramener au même SCN en rejouant toutes les modifications depuis la sauvegarde ; en NOARCHIVELOG, ces modifications ont été écrasées dans le redo en ligne.
- **Restaurer ou récupérer ?** Restaurer = recopier les fichiers depuis une sauvegarde. Récupérer = appliquer le redo à ces fichiers pour les faire avancer.
- **Que fait `BEGIN BACKUP` ? Pourquoi RMAN n'en a pas besoin ?** Il fige le SCN de point de contrôle dans l'en-tête des fichiers et journalise des blocs entiers à la première modification, pour réparer les blocs fracturés copiés par un outil du système. RMAN lit les blocs via Oracle et relit les blocs incohérents.
- **Pourquoi le `rm` n'a-t-il pas provoqué d'erreur tout de suite ?** Linux garde les données d'un fichier supprimé tant qu'un processus l'a ouvert ; Oracle avait les fichiers ouverts. La fermeture de la PDB les a libérés ; la réouverture a échoué.
- **Pourquoi `RESETLOGS` en NOARCHIVELOG et pas dans le scénario PDB ?** NOARCHIVELOG : on a restauré un ancien fichier de contrôle sans appliquer de redo (récupération incomplète), il faut repartir avec un nouvel historique de redo (nouvelle incarnation). Scénario PDB : fichier de contrôle courant, récupération complète jusqu'au bout du redo — rien à réinitialiser.
- **Pourquoi toute la CDB est-elle restée MOUNTED en NOARCHIVELOG ?** Après `SHUTDOWN ABORT`, l'ouverture exige une récupération d'instance sur tous les fichiers de données ; certains manquaient.
- **Comment prouvez-vous qu'aucune donnée n'est perdue ?** Des marqueurs insérés après la sauvegarde : l'un seulement dans une archive, l'autre seulement dans le redo en ligne ; les deux reviennent. Plus le nombre de lignes et `V$RECOVER_FILE` vide.
- **Comment prouvez-vous que SERVICE_PDB n'a jamais été interrompue ?** Une opération par seconde avec une nouvelle connexion ; `LAG` donne le plus grand écart entre deux opérations : ~2 s.
- **Pourquoi un propriétaire « schema only » ?** Personne ne peut se connecter comme propriétaire et contourner rôles et quotas.
- **Pourquoi les procédures ont-elles besoin de privilèges directs ?** Le PL/SQL en droits du définisseur ignore les rôles.
- **Pourquoi des triggers et pas seulement le package ?** Un développeur pourrait faire un `INSERT` direct ; les triggers s'appliquent à toute écriture.
- **À quoi sert `FOR UPDATE` dans `p_creer_reservation` ?** À verrouiller la ligne du voyage jusqu'au COMMIT, pour que deux réservations simultanées ne prennent pas toutes deux les dernières places.
- **À froid ou à chaud en production ?** À chaud (RMAN) en ARCHIVELOG : pas d'arrêt, récupération complète.
- **Pourquoi les archives sont-elles sur un autre volume ?** Perdues avec les fichiers de données, elles rendraient la récupération impossible.
- **Que contient un fichier de contrôle ?** Nom/DBID de la base, liste et état des fichiers de données et des redo logs, SCN courant, historique des journaux, enregistrements des sauvegardes RMAN.

---

## 9. Dépannage et repartir de zéro

- **Conteneur arrêté (après un redémarrage) :** `docker compose up -d`, attendre `DATABASE IS READY TO USE!` dans `docker logs`.
- **« ORA-01109: database not open » dans le script 11 :** la PDB est en panne : normal entre les étapes 33 et 34/35.
- **Un script RMAN échoue à mi-chemin, base en MOUNT :** `sqlplus / as sysdba` → `ALTER DATABASE OPEN;`
- **Rejouer la phase NOARCHIVELOG après le passage en ARCHIVELOG :** `SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `ALTER DATABASE NOARCHIVELOG;`, `ALTER DATABASE OPEN;` (et refaire des sauvegardes à froid). Plus simple : repartir de zéro.
- **Repartir de zéro :** `docker compose down -v` (supprime la base **et** les sauvegardes), puis la section 2.2 et les scripts 01 → 11.
- **Place disque :** base ~3,5 Go, sauvegardes à froid ~500 Mo chacune, à chaud ~80-90 Mo, les archives grossissent avec l'activité. Vérifier avec `docker system df -v`. Les anciennes archives se suppriment avec RMAN : `DELETE NOPROMPT ARCHIVELOG ALL;` (puis refaire une sauvegarde).
