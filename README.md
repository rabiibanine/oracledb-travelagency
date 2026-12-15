# oracledb-travelagency
An Oracle PDB showcasing multiple features.

Oracle DBA end-of-module project, **Sujet 6: Agence de voyages** (Rabii & Yahya).

- Plan: [`docs/PLAN.md`](docs/PLAN.md)
- Decisions: [`docs/decisions/`](docs/decisions/)
- Changelog: [`CHANGELOG.md`](CHANGELOG.md)
- Guides / walkthroughs : [français](docs/walkthroughs/fr/) · [English](docs/walkthroughs/en/) (commencer par le guide 08 : récapitulatif / start with walkthrough 08: summary)
- Rapport : [`report/rapport.pdf`](report/rapport.pdf)
- Soutenance : [`demo/DEMO.md`](demo/DEMO.md)

## Démarrage rapide

Prérequis : Docker avec Compose, ~8 Go libres (image ~4,5 Go + base ~3,5 Go).

```bash
./scripts/shell/00_preparer_hote.sh   # crée oradata/, backups/ et .env (mots de passe de démo)
docker compose up -d                  # démarre Oracle 21c XE (premier démarrage : 1 à 2 min)
./scripts/shell/01_creer_pdbs.sh      # supprime XEPDB1, crée AGENCE_PDB et SERVICE_PDB
./scripts/shell/02_creer_schema_agence.sh  # schéma AGENCE_APP + ~7 700 lignes générées + contrôles
./scripts/shell/03_creer_utilisateurs.sh   # profils, rôles, comptes admin/dev/lecteur
./scripts/shell/04_tester_securite.sh      # 17 tests de sécurité (tous doivent être [OK])
./scripts/shell/05_creer_plsql.sh          # package PKG_AGENCE, triggers, job + 19 tests PL/SQL
./scripts/shell/08_creer_service.sh        # PDB Comptabilité : schéma + 2 000 écritures
./scripts/shell/06_charge_continue.sh 60   # requêtes continues sur SERVICE_PDB (1/s)
./scripts/shell/07_verifier_continuite.sh 5  # aucun trou dans HEARTBEAT ?
# Phase 5 : NOARCHIVELOG
./scripts/shell/10_sauvegarde_froid_manuelle.sh        # SHUTDOWN + tar de tous les fichiers
./scripts/shell/11_sauvegarde_froid_rman.sh            # RMAN en MOUNT
./scripts/shell/12_panne_noarchivelog.sh               # perte des fichiers de AGENCE_PDB
./scripts/shell/13_restauration_noarchivelog_manuelle.sh   # ou 14_restauration_noarchivelog_rman.sh
# Phase 6 : ARCHIVELOG et scénario du sujet 6
./scripts/shell/20_passer_archivelog.sh
./scripts/shell/21_sauvegarde_chaud_manuelle.sh        # BEGIN/END BACKUP sur AGENCE_PDB
./scripts/shell/22_sauvegarde_chaud_rman.sh            # BACKUP PLUGGABLE DATABASE ... PLUS ARCHIVELOG
./scripts/shell/06_charge_continue.sh 600 &            # charge continue sur SERVICE_PDB (autre terminal)
./scripts/shell/23_panne_pdb_agence.sh                 # perte des fichiers de AGENCE_PDB
./scripts/shell/24_restauration_pdb_manuelle.sh        # ou 25_restauration_pdb_rman.sh
# Rapport et soutenance
./report/build.sh                                      # report/rapport.pdf
./demo/00_preparer_demo.sh && ./demo/01_demo.sh        # voir demo/DEMO.md
```

Console SQL*Plus en SYSDBA : `docker exec -it oracle-agence sqlplus / as sysdba`
