# Guide 00 : Mise en place du projet et environnement Oracle (phase 0)

> Version anglaise : [`../en/00-environment.md`](../en/00-environment.md)
> PR concernées : #1 (mise en place du projet) et #2 (environnement Docker et PDB).

Ce guide explique ce que contient le dépôt après la phase 0, comment tout lancer depuis zéro, ce que l'on doit obtenir, et pourquoi les choses ont été faites ainsi. À lire avec [`docs/PLAN.md`](../../PLAN.md).

---

## 1. Les notions clés en deux minutes

- **CDB (base conteneur)** : une instance Oracle (mémoire et processus) et les fichiers communs : fichiers de contrôle, redo logs, `SYSTEM`/`SYSAUX`/`UNDO` du conteneur racine (`CDB$ROOT`). La nôtre s'appelle `XE`.
- **PDB (base enfichable)** : une base autonome « branchée » dans la CDB, avec ses propres fichiers de données, utilisateurs et schémas. Elle peut être ouverte, fermée, sauvegardée et restaurée **indépendamment** des autres PDB. C'est tout l'intérêt du sujet 6 : on perd les fichiers d'une PDB et l'autre continue de tourner.
- **`PDB$SEED`** : un modèle en lecture seule qu'Oracle copie pour créer une nouvelle PDB.
- **Tablespace / fichier de données** : un tablespace est un espace de stockage logique, stocké dans un ou plusieurs fichiers de données (`.dbf`). Chaque PDB a son tablespace applicatif (`TS_AGENCE`, `TS_SERVICE`).
- **NOARCHIVELOG vs ARCHIVELOG** : par défaut (NOARCHIVELOG), les redo logs pleins sont écrasés, donc on ne peut restaurer qu'à l'instant de la dernière sauvegarde. En ARCHIVELOG, chaque redo log plein est d'abord copié (archivé), ce qui permet de rejouer toutes les modifications depuis la sauvegarde (« restauration complète »). XE démarre en NOARCHIVELOG ; on bascule plus tard (phase B du plan).

```
            CDB XE (Oracle 21c XE, conteneur Docker « oracle-agence »)
 ┌─────────────────────────────────────────────────────────────┐
 │ CDB$ROOT : SYSTEM, SYSAUX, UNDO, redo logs, fichiers contrôle │
 ├──────────────────────────────┬──────────────────────────────┤
 │ AGENCE_PDB                   │ SERVICE_PDB (Comptabilité)   │
 │  tablespace TS_AGENCE        │  tablespace TS_SERVICE       │
 │  ← ses fichiers sont « perdus »│  ← doit rester OUVERTE     │
 └──────────────────────────────┴──────────────────────────────┘
```

---

## 2. Contenu du dépôt

| Chemin | Rôle |
|---|---|
| `AGENTS.md` / `CLAUDE.md` | Description du projet et règles pour les agents IA et les humains. `CLAUDE.md` contient seulement `@AGENTS.md` (Claude Code lit CLAUDE.md et suit l'import). |
| `docs/PLAN.md` | Le plan complet. `[GUESS]` = hypothèse non confirmée, `[VERIFIED]` = vérifié sur la machine de Rabii. |
| `docs/decisions/` | Un fichier par décision, avec sa justification (ADR). À lire avant de changer de direction. |
| `CHANGELOG.md` | Journal daté des modifications. |
| `docs/walkthroughs/{en,fr}/` | Ces guides, un par phase, dans les deux langues. |
| `docs/sujet/` | L'énoncé du professeur (images). |
| `compose.yaml` | Démarre Oracle 21c XE (image `gvenzl/oracle-xe:21`) avec 3 montages. |
| `.env.example` | Modèle pour `.env` : mots de passe de démo, nom du conteneur, port. `.env` est ignoré par git. |
| `scripts/shell/env.sh` | Variables et fonctions communes, chargées par tous les scripts shell. |
| `scripts/shell/00_preparer_hote.sh` | Crée `oradata/`, `backups/{froid,chaud,rman,arch}` et `.env`. |
| `scripts/shell/01_creer_pdbs.sh` | Attend la base, puis exécute les 4 scripts SQL ci-dessous. |
| `scripts/sql/00_cdb/00_supprimer_xepdb1.sql` | Supprime la PDB par défaut `XEPDB1`, inutile ici. |
| `scripts/sql/00_cdb/01_creer_pdbs.sql` | Crée `AGENCE_PDB` et `SERVICE_PDB` à partir de `PDB$SEED`, les ouvre et sauvegarde leur état. |
| `scripts/sql/00_cdb/02_creer_tablespaces.sql` | Crée `TS_AGENCE` et `TS_SERVICE` et en fait le tablespace par défaut de chaque PDB. |
| `scripts/sql/00_cdb/03_verifier_architecture.sql` | Affiche le mode d'archivage, les PDB, les fichiers de données, de contrôle et les redo logs (utile pour le rapport). |

### Les trois montages de `compose.yaml`

| Dossier hôte | Dossier conteneur | Pourquoi |
|---|---|---|
| `./oradata` | `/opt/oracle/oradata` | Les fichiers de la base, visibles depuis l'hôte pour la démo. |
| `./backups` | `/backups` | Toutes les sauvegardes et archives, **hors** de `oradata`, pour qu'elles survivent à la panne simulée. |
| `./scripts` | `/scripts` (lecture seule) | SQL*Plus et RMAN dans le conteneur exécutent directement nos scripts. |

### Fonctions de `env.sh`

- `sql_sysdba <script> [args]` : exécute `scripts/<script>` avec `sqlplus / as sysdba` dans le conteneur. Pas de mot de passe : dans le conteneur, l'utilisateur système `oracle` est reconnu (authentification par l'OS).
- `attendre_base` : attend que la CDB **et** toutes les PDB soient en `READ WRITE`. L'image complète n'a pas de « health check » Docker, on interroge donc Oracle directement.

---

## 3. Tout lancer depuis zéro

Prérequis : Docker avec Compose, environ 8 Go libres (image ~4,5 Go + base ~3,5 Go).

```bash
git clone git@github.com:rabiibanine/oracledb-travelagency.git
cd oracledb-travelagency
./scripts/shell/00_preparer_hote.sh    # dossiers + .env (mots de passe de démo)
docker compose up -d                   # 1er démarrage : téléchargement de l'image, puis 1-2 min d'ouverture
./scripts/shell/01_creer_pdbs.sh       # supprime XEPDB1, crée les deux PDB et leurs tablespaces
```

### Résultat attendu de `01_creer_pdbs.sh` (fin)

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

Le relancer ne pose aucun problème : il affiche `déjà présente : ignorée` et ne modifie rien.

### Commandes utiles

```bash
docker exec -it oracle-agence sqlplus / as sysdba        # console SQL*Plus en SYSDBA
docker exec -it oracle-agence rman target /              # console RMAN
docker logs -f oracle-agence                             # alert log / messages de démarrage
docker compose stop                                      # arrêt propre (la base est fermée)
```

Dans SQL*Plus :

```sql
SHOW PDBS                                   -- liste des PDB et leur état
ALTER SESSION SET CONTAINER = AGENCE_PDB;   -- « entrer » dans une PDB
SHOW CON_NAME                               -- dans quel conteneur suis-je ?
```

---

## 4. Pourquoi ces choix (décisions)

| Décision | Raison en bref |
|---|---|
| [0001](../../decisions/0001-oracle-xe-21-full-docker.md) Image complète `gvenzl/oracle-xe:21` | L'image `21-slim` **ne contient pas `rman`** (vérifié dans l'image), or RMAN est obligatoire. |
| [0002](../../decisions/0002-decision-log-format.md) Décisions + changelog | Pour que chacun (ou chaque session IA) sache pourquoi les choses ont été faites. |
| [0003](../../decisions/0003-feature-branch-workflow.md) Branches de fonctionnalité | Pas de commit direct sur `main` ; Rabii relit, puis une PR est ouverte et Rabii la fusionne. |
| [0004](../../decisions/0004-french-latex-report.md) Français + LaTeX | Rapport et commentaires en français ; LaTeX avec Plus Jakarta Sans (titres) et Inter (texte). |
| [0005](../../decisions/0005-drop-xepdb1.md) Suppression de `XEPDB1` | Inutile, et libère ~650 Mo sur le disque et dans chaque sauvegarde complète. |
| [0006](../../decisions/0006-compose-root-and-docker-exec.md) Compose à la racine, `docker exec` | `.env` est lu à la racine ; les fichiers de `oradata/` appartiennent à l'uid 54321, donc copies et suppressions se font dans le conteneur (sans sudo). |

---

## 5. Ce que nous avons vérifié (et les pièges)

- `SHUTDOWN IMMEDIATE` dans SQL*Plus **n'arrête pas le conteneur**, et `STARTUP MOUNT` fonctionne. C'est indispensable pour les sauvegardes à froid et RMAN, qui demandent une base fermée ou montée.
- Après un redémarrage, les deux PDB se rouvrent seules grâce à `ALTER PLUGGABLE DATABASE ... SAVE STATE`.
- La CDB s'ouvre quelques secondes **avant** les PDB : c'est pourquoi `attendre_base` vérifie aussi `V$PDBS`.
- Piège : quand une requête échoue, SQL*Plus réaffiche son texte. La première version de `attendre_base` cherchait le mot `PRET` et le trouvait dans la requête réaffichée, donc annonçait « prête » trop tôt. Elle exige maintenant une ligne égale à `PRET` (`grep -x`).
- `ls oradata/XE` depuis l'hôte donne « permission denied » : c'est normal (les fichiers appartiennent à l'utilisateur `oracle` du conteneur). Utiliser `docker exec oracle-agence ls -l /opt/oracle/oradata/XE`.

---

## 6. Questions à préparer (soutenance)

- *Pourquoi deux PDB dans une CDB plutôt que deux bases ?* Instance et mémoire partagées, mais fichiers indépendants : on peut restaurer une PDB pendant que l'autre reste ouverte.
- *Pourquoi les sauvegardes sont-elles hors de `oradata` ?* Une sauvegarde rangée à côté des fichiers qu'elle protège est perdue avec eux.
- *Pourquoi chaque PDB a-t-elle son propre dossier ?* `FILE_NAME_CONVERT` place les fichiers de chaque PDB dans un dossier dédié, donc la panne (et la restauration) ne touche qu'une seule PDB.

---

## 7. Phase suivante

Phase 1 : le schéma `AGENCE_APP` (clients, destinations, voyages, réservations, paiements) et un générateur PL/SQL de plus de 1 000 lignes. Voir la section 3.1 du plan.
