# Guide 05 : Sauvegardes à froid et restauration NOARCHIVELOG (phase 5)

> Version anglaise : [`../en/05-cold-backups-noarchivelog.md`](../en/05-cold-backups-noarchivelog.md)
> Répond aux consignes : *« sauvegarde à froid, d'abord manuelle puis avec RMAN »* et *« restauration non archivée (NOARCHIVELOG), avec vérification des données »*.

---

## 1. Notions

- **Sauvegarde à froid** : prise pendant que la base est **arrêtée proprement**. Tous les fichiers sont cohérents (même SCN), une simple copie est donc une sauvegarde valide. C'est la seule sauvegarde possible en mode NOARCHIVELOG.
- **NOARCHIVELOG** : les redo logs sont réécrits en boucle, rien n'est archivé. Après une perte, on ne peut revenir qu'à la **dernière sauvegarde complète**. Tout ce qui a été fait ensuite est perdu.
- **Ce qu'il faut copier** : tous les fichiers de données (racine, `PDB$SEED`, chaque PDB), les fichiers de contrôle, les redo logs, le SPFILE et le fichier de mots de passe. Les fichiers temporaires sont inutiles (Oracle les recrée).

---

## 2. Les scripts, dans l'ordre

| Étape | Script | Ce qui se passe |
|---|---|---|
| A1 | `10_sauvegarde_froid_manuelle.sh` | Photographie des données → liste des fichiers depuis `V$DATAFILE`, `V$CONTROLFILE`, `V$LOGFILE` → `SHUTDOWN IMMEDIATE` → `tar -czP` des 21 fichiers dans `backups/froid/manuel/cdb.tar.gz` → `STARTUP` |
| A2 | `11_sauvegarde_froid_rman.sh` | Photographie → RMAN : `SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `BACKUP AS COMPRESSED BACKUPSET DATABASE`, sauvegarde du fichier de contrôle et du SPFILE → `OPEN` |
| A3 | `12_panne_noarchivelog.sh` | Insère un client **MARQUEUR** (modification postérieure à la sauvegarde) → `SHUTDOWN ABORT` → supprime les fichiers de données de AGENCE_PDB → `STARTUP` échoue |
| A4 | `13_restauration_noarchivelog_manuelle.sh` | `SHUTDOWN ABORT` → extraction de tous les fichiers par-dessus les actuels → `STARTUP` → comparaison avec la photographie |
| A5 | `14_restauration_noarchivelog_rman.sh` | RMAN : `RESTORE CONTROLFILE`, `MOUNT`, `RESTORE DATABASE`, `RECOVER DATABASE NOREDO`, `OPEN RESETLOGS` → comparaison |

Relancer A3 avant A5 pour avoir quelque chose à réparer.

```bash
./scripts/shell/10_sauvegarde_froid_manuelle.sh
./scripts/shell/11_sauvegarde_froid_rman.sh
./scripts/shell/12_panne_noarchivelog.sh
./scripts/shell/13_restauration_noarchivelog_manuelle.sh
./scripts/shell/12_panne_noarchivelog.sh
./scripts/shell/14_restauration_noarchivelog_rman.sh
```

Mesures sur la machine de Rabii : sauvegarde manuelle 513 Mo en ~1 min 30, sauvegarde RMAN 552 Mo en ~1 min 40, restauration manuelle ~30 s, restauration RMAN ~1 min 20.

---

## 3. Ce que l'on voit

**Panne (A3)** :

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

À noter : **toute la CDB reste montée**, SERVICE_PDB comprise. Après un `SHUTDOWN ABORT`, Oracle doit faire une récupération d'instance, qui a besoin de tous les fichiers de données. Bon argument pour la soutenance : en NOARCHIVELOG, perdre une PDB arrête tout.

**Restauration (A4 / A5)** :

```
>> Données identiques à la référence (7 tables comparées).
>> Données identiques à la référence (3 tables comparées).
>> Marqueurs présents : 0 (attendu 0 : en NOARCHIVELOG, ce qui suit la sauvegarde est perdu)
```

---

## 4. Fonctionnement de la vérification

- `sql/90_verif/00_etat_donnees.sql` prend une **photographie** : pour chaque table d'un schéma, le nombre de lignes et une empreinte (somme des `ORA_HASH` de toutes les colonnes de chaque ligne). Deux photographies identiques = mêmes données, ligne pour ligne.
- La photographie est prise **au moment de la sauvegarde** et comparée avec `diff` après la restauration (`comparer_etats`).
- Le **marqueur** est un client nommé `MARQUEUR` inséré après la sauvegarde. En NOARCHIVELOG il doit disparaître (0) ; en ARCHIVELOG (phase 6) il doit être conservé.

---

## 5. Pourquoi la restauration RMAN se déroule ainsi

1. `STARTUP NOMOUNT` + `RESTORE CONTROLFILE FROM '/backups/rman/froid/controlfile.bkp'` : le fichier de contrôle de l'époque de la sauvegarde ; il sait où sont les pièces RMAN.
2. `ALTER DATABASE MOUNT` + `RESTORE DATABASE` : tous les fichiers de données sont réécrits depuis les pièces.
3. `RECOVER DATABASE NOREDO` : indique à RMAN qu'il n'y a aucun redo à appliquer (rien n'a été archivé).
4. `ALTER DATABASE OPEN RESETLOGS` : obligatoire après la restauration d'un fichier de contrôle ; démarre une nouvelle *incarnation* avec de nouveaux redo logs.
5. `ALTER PLUGGABLE DATABASE ALL OPEN`.

---

## 6. Pièges rencontrés

- Les dossiers de sauvegarde sont créés par l'utilisateur `oracle` du conteneur, mais les scripts de l'hôte y écrivent les photographies : `Permission denied`. Les dossiers sont maintenant créés en mode 777.
- `$ORACLE_HOME/dbs/spfileXE.ora` est un **lien symbolique** dans l'image gvenzl ; `tar` n'aurait sauvegardé que le lien. On copie les vrais fichiers dans `oradata/dbconfig/XE/`.
- La sauvegarde automatique du fichier de contrôle par RMAN allait par défaut dans `$ORACLE_HOME/dbs`, c'est-à-dire dans le conteneur et pas dans `backups/`. Elle est configurée vers `/backups/rman/autobackup/`.

---

## 7. Questions à préparer (soutenance)

- *Pourquoi arrêter la base pour une sauvegarde à froid ?* Les fichiers ouverts changent en permanence ; ce n'est qu'après un arrêt propre qu'ils sont tous cohérents au même SCN.
- *Pourquoi RMAN ne peut-il pas sauvegarder une base ouverte en NOARCHIVELOG ?* Une sauvegarde à chaud est incohérente et a besoin des archives pour être réparée ; sans archives, elle serait inutilisable.
- *Pourquoi restaurer toute la CDB et pas seulement la PDB agence ?* Ses fichiers seraient plus anciens que le reste de la base, et sans archives il est impossible de les remettre à niveau.
- *À quoi sert `RESETLOGS` ?* Il remet à zéro la séquence des journaux et crée une nouvelle incarnation ; les anciennes sauvegardes appartiennent à l'incarnation précédente.
- *Qu'est-ce qui est perdu ?* Tout ce qui a suivi la sauvegarde : ici, la ligne marqueur.

---

## 8. Phase suivante

Phase 6 : passage en ARCHIVELOG, sauvegardes à chaud (manuelle et RMAN) de AGENCE_PDB, et le scénario du sujet 6 : perdre la PDB agence pendant que la Comptabilité continue de tourner, restaurer uniquement cette PDB, sans perte de données.
