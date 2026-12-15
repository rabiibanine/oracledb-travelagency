# Guide 06 : ARCHIVELOG, sauvegardes à chaud et restauration de la seule PDB (phase 6)

> Version anglaise : [`../en/06-archivelog-pdb-restore.md`](../en/06-archivelog-pdb-restore.md)
> Répond aux consignes : *« sauvegarde à chaud, manuelle puis RMAN »*, *« restauration complète en ARCHIVELOG avec vérification »* et au **scénario du sujet 6** : perdre la PDB agence pendant que la PDB Comptabilité continue de travailler, restaurer uniquement cette PDB, manuellement puis avec RMAN.

---

## 1. Notions

- **ARCHIVELOG** : chaque redo log plein est copié dans `/backups/arch` avant d'être réutilisé. Sauvegarde + toutes les archives + redo en ligne = chaque modification validée peut être rejouée : **restauration complète, sans perte**.
- **Sauvegarde à chaud** : prise pendant que la base est ouverte et utilisée. Les fichiers copiés sont incohérents ; le redo produit pendant et après la copie les répare lors de la récupération.
- **`BEGIN BACKUP`** : gèle l'en-tête des fichiers de données (la récupération sait d'où repartir) et journalise des blocs complets à leur première modification (protège contre les blocs copiés à moitié écrits).
- **Récupération au niveau PDB** : les fichiers d'une PDB peuvent être restaurés et récupérés pendant que la racine et les autres PDB restent ouvertes. Ce n'est possible qu'en ARCHIVELOG.

---

## 2. Les scripts, dans l'ordre

| Étape | Script | Ce qui se passe |
|---|---|---|
| B | `20_passer_archivelog.sh` | Destination des archives `/backups/arch`, `SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `ALTER DATABASE ARCHIVELOG`, `OPEN`, `ARCHIVE LOG LIST` |
| C1 | `21_sauvegarde_chaud_manuelle.sh` | Dans AGENCE_PDB : `BEGIN BACKUP` → `tar` des 4 fichiers de données (base ouverte) → `END BACKUP` → `ARCHIVE LOG CURRENT` |
| C2 | `22_sauvegarde_chaud_rman.sh` | `BACKUP AS COMPRESSED BACKUPSET PLUGGABLE DATABASE agence_pdb PLUS ARCHIVELOG` |
| C3 | `06_charge_continue.sh 600` | Requêtes continues sur SERVICE_PDB, une par seconde (second terminal) |
| C4 | `23_panne_pdb_agence.sh` | 3 réservations + bascule de journal + marqueur, photographie « juste avant la panne », `rm` des fichiers de AGENCE_PDB, `CLOSE ABORT`, la réouverture échoue |
| C5 | `24_restauration_pdb_manuelle.sh` | Extraction des 4 fichiers, `RECOVER AUTOMATIC DATAFILE 20,21,22,26`, ouverture de la PDB, vérifications |
| C6 | `25_restauration_pdb_rman.sh` | `RESTORE PLUGGABLE DATABASE agence_pdb; RECOVER PLUGGABLE DATABASE agence_pdb;` ouverture, vérifications |
| C7 | `26_verifier_restauration_pdb.sh` | Appelé par C5 et C6 (peut être lancé seul) |

```bash
./scripts/shell/20_passer_archivelog.sh
./scripts/shell/21_sauvegarde_chaud_manuelle.sh
./scripts/shell/22_sauvegarde_chaud_rman.sh
# terminal 2 :
./scripts/shell/06_charge_continue.sh 600
# terminal 1 :
./scripts/shell/23_panne_pdb_agence.sh
./scripts/shell/24_restauration_pdb_manuelle.sh
./scripts/shell/23_panne_pdb_agence.sh
./scripts/shell/25_restauration_pdb_rman.sh
```

Mesures : sauvegarde à chaud manuelle 82 Mo en 16 s ; sauvegarde à chaud RMAN 92 Mo en 23 s ; restauration manuelle 7 s ; restauration RMAN 20 s.

---

## 3. Ce que l'on voit

**Panne (C4)**, pendant que le terminal 2 continue d'afficher des lignes `SERVICE_PDB OK` :

```
>> 4. Fermeture brutale de la PDB et tentative de réouverture
ORA-01157: cannot identify/lock data file 26 - see DBWR trace file
ORA-01110: data file 26: '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
PDB$SEED     READ ONLY
AGENCE_PDB   MOUNTED
SERVICE_PDB  READ WRITE
```

Comparer avec la phase 5 : là, toute la CDB restait montée. Ici, seule AGENCE_PDB est arrêtée.

**Restauration RMAN (C6)** :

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

## 4. Pourquoi chaque vérification compte

1. **`V$RECOVER_FILE` vide, fichiers ONLINE** : Oracle lui-même confirme qu'il ne reste rien à récupérer.
2. **Photographie identique à celle prise *juste avant la panne*** (et non au moment de la sauvegarde, comme en phase 5) : prouve que *rien* n'a été perdu, y compris les 3 réservations faites après la sauvegarde.
3. **Marqueurs présents** : un marqueur a été archivé, le dernier n'était que dans le redo en ligne. Les deux sont revenus : la récupération a utilisé les archives **et** le redo en ligne.
4. **Écart maximal HEARTBEAT ≤ 10 s** : SERVICE_PDB ne s'est jamais arrêtée pendant la panne et la restauration.

---

## 5. Pièges rencontrés

- Supprimer les fichiers d'une PDB ouverte ne produit d'abord aucun effet visible : Linux garde les fichiers supprimés lisibles tant qu'un processus les a ouverts. `CLOSE ABORT` les libère, et la réouverture échoue ensuite. Cela confirme l'hypothèse [GUESS] du plan.
- La vérification de continuité regardait d'abord les 15 dernières minutes, qui incluaient le trou entre deux exécutions séparées de la charge, et signalait « INTERRUPTION ». Elle part maintenant du début de l'exécution en cours (`backups/charge_debut.txt`).
- `v$archived_log` liste aussi des entrées qui pointent vers les redo logs en ligne ; l'affichage filtre sur `/backups/arch/`.

---

## 6. Questions à préparer (soutenance)

- *Pourquoi faut-il ARCHIVELOG pour restaurer une seule PDB ?* Les fichiers restaurés sont plus anciens que le reste de la CDB ; seul le redo depuis la sauvegarde peut les remettre au même point. Sans archives, ce redo est perdu.
- *Que fait exactement `BEGIN BACKUP` ?* Il gèle le point de contrôle dans l'en-tête des fichiers et journalise l'image complète des blocs à leur première modification, pour gérer les blocs fracturés.
- *Pourquoi `ARCHIVE LOG CURRENT` après `END BACKUP` ?* Pour que le redo couvrant la copie soit dans une archive : la sauvegarde reste utilisable même si les redo en ligne sont perdus.
- *Pourquoi RMAN n'a-t-il pas besoin de `BEGIN BACKUP` ?* RMAN lit les blocs via Oracle et relit tout bloc incohérent : il n'y a pas de bloc fracturé.
- *Pourquoi pas de `RESETLOGS` ici ?* C'est une récupération complète avec le fichier de contrôle courant ; la CDB n'a jamais été fermée.
- *Manuel ou RMAN ?* Manuel : il faut connaître la liste des fichiers, l'ordre et les commandes ; source d'erreurs. RMAN : suit sauvegardes et archives dans le fichier de contrôle, choisit quoi restaurer, compresse, vérifie les blocs.

---

## 7. Phase suivante

Phase 7 : le rapport LaTeX en français.
