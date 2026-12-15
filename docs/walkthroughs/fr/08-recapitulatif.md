# Guide 08 : Récapitulatif du projet (à lire en premier)

> Version anglaise : [`../en/08-summary.md`](../en/08-summary.md)
> Une page pour voir tout le projet, relier chaque exigence du sujet à sa preuve et savoir où regarder ensuite.

## 1. Exigences → où c'est fait → preuve

| Exigence (sujet) | Scripts | Preuve | Guide |
|---|---|---|---|
| PDB dédiée, ≥4 tables, ≥1 000 lignes générées | `01_creer_pdbs.sh`, `02_creer_schema_agence.sh` | 6 tables, 7 715 lignes, 5 contrôles de cohérence OK, identiques à chaque exécution | 00, 01 |
| 3 profils d'utilisateurs (admin, dev, lecture seule) : rôles, quotas, profil de mots de passe, privilèges | `03_creer_utilisateurs.sh` | `04_tester_securite.sh` : 17/17 tests OK | 02 |
| PL/SQL : fonctions, procédures, déclencheurs, curseurs | `05_creer_plsql.sh` | 19/19 tests PL/SQL OK | 03 |
| Seconde PDB + requêtes continues | `08_creer_service.sh`, `06_charge_continue.sh` | HEARTBEAT, écart maximal mesuré par `07_verifier_continuite.sh` | 04 |
| Sauvegarde à froid, manuelle puis RMAN | `10_…`, `11_…` | 513 Mo / 552 Mo, CDB complète | 05 |
| Restauration NOARCHIVELOG + vérification | `12_…`, `13_…`, `14_…` | Données identiques à la photographie de la sauvegarde ; marqueur postérieur perdu (attendu) | 05 |
| Sauvegarde à chaud, manuelle puis RMAN | `20_…`, `21_…`, `22_…` | `V$BACKUP` ACTIVE pendant la copie ; RMAN `PLUS ARCHIVELOG` | 06 |
| Perdre AGENCE_PDB pendant que SERVICE_PDB reste active | `23_panne_pdb_agence.sh` | `ORA-01157`, AGENCE_PDB MOUNTED, SERVICE_PDB READ WRITE | 06 |
| Restaurer **uniquement** AGENCE_PDB, manuellement puis RMAN, restauration complète | `24_…`, `25_…`, `26_…` | Données identiques à la photographie *d'avant la panne*, marqueurs présents, `V$RECOVER_FILE` vide, écart max SERVICE_PDB ~1 s | 06 |
| Démarche de gestion des pannes | rapport section 10 | Démarche en 7 étapes + tableau NOARCHIVELOG / ARCHIVELOG | 07 |
| Rapport de 10 à 15 pages | `report/build.sh` | `report/rapport.pdf`, 15 pages, en français | 07 |
| Scripts commentés | `scripts/{sql,rman,shell}` | chaque script a un en-tête (objectif, usage, résultat), commentaires en français | tous |
| Soutenance de 10 à 15 min avec démonstration | `demo/` | `demo/DEMO.md` (12 min), `01_demo.sh`, exécution enregistrée de secours | cette page |

## 2. Tout reconstruire depuis zéro

```bash
./scripts/shell/00_preparer_hote.sh && docker compose up -d
./scripts/shell/01_creer_pdbs.sh
./scripts/shell/02_creer_schema_agence.sh
./scripts/shell/03_creer_utilisateurs.sh && ./scripts/shell/04_tester_securite.sh
./scripts/shell/05_creer_plsql.sh
./scripts/shell/08_creer_service.sh
# La phase 5 nécessite NOARCHIVELOG (une base neuve est en NOARCHIVELOG) :
./scripts/shell/10_sauvegarde_froid_manuelle.sh && ./scripts/shell/11_sauvegarde_froid_rman.sh
./scripts/shell/12_panne_noarchivelog.sh && ./scripts/shell/13_restauration_noarchivelog_manuelle.sh
./scripts/shell/12_panne_noarchivelog.sh && ./scripts/shell/14_restauration_noarchivelog_rman.sh
# Phase 6 (passe définitivement en ARCHIVELOG) :
./scripts/shell/20_passer_archivelog.sh
./scripts/shell/21_sauvegarde_chaud_manuelle.sh && ./scripts/shell/22_sauvegarde_chaud_rman.sh
./scripts/shell/06_charge_continue.sh 900    # dans un second terminal
./scripts/shell/23_panne_pdb_agence.sh && ./scripts/shell/24_restauration_pdb_manuelle.sh
./scripts/shell/23_panne_pdb_agence.sh && ./scripts/shell/25_restauration_pdb_rman.sh
```

Disque : image ~4,5 Go + base ~3,5 Go + sauvegardes ~1,3 Go. Supprimer `backups/froid` et `backups/rman/froid` après la phase 5 si la place manque.

## 3. La soutenance

Voir [`demo/DEMO.md`](../../../demo/DEMO.md) : déroulé minuté, qui dit quoi, et que faire en cas d'échec. Répéter avec `DEMO_AUTO=1 ./demo/01_demo.sh` (sans pauses).

## 4. État actuel de la machine de Rabii (15/12/2026)

- Conteneur `oracle-agence`, base en **ARCHIVELOG**, les deux PDB ouvertes.
- Sauvegardes à chaud récentes de AGENCE_PDB dans `backups/chaud/manuel` et `backups/rman/chaud` ; sauvegardes à froid de la phase 5 dans `backups/froid` et `backups/rman/froid` (elles appartiennent à une incarnation précédente et ne servent plus).
- Environ 2,6 Go libres sur le disque.

## 5. À faire par vous (non automatisable)

- Lire ensemble les guides 00 → 07 (même contenu dans les deux langues).
- Ajouter vos noms complets / groupe / enseignant sur la page de titre du rapport si nécessaire, puis `./report/build.sh`.
- Répéter la démonstration deux fois, chronomètre en main.

## 6. Où trouver le « pourquoi »

- Décisions 0001 → 0017 dans `docs/decisions/`.
- `CHANGELOG.md` pour ce qui a changé et quand.
- La section « Pièges » de chaque guide pour les problèmes rencontrés et leur solution.
