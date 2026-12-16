# oracledb-travelagency

Projet de fin de module « Administration des bases de données » (Oracle), **Sujet 6 : Agence de voyages** (Rabii & Yahya).
Oracle 21c XE dans Docker : une CDB avec deux PDB (`AGENCE_PDB`, `SERVICE_PDB`), sécurité, PL/SQL, sauvegardes à froid et à chaud (manuelles et RMAN), et restauration de la seule `AGENCE_PDB` pendant que `SERVICE_PDB` continue de travailler.

- **Guide pas à pas (à lire en premier)** : [français](docs/walkthroughs/fr/guide.md) · [English](docs/walkthroughs/en/guide.md)
- Rapport : [`report/rapport.pdf`](report/rapport.pdf) (sources `report/rapport.tex`, compilation `./report/build.sh`)
- Soutenance : diapositives [`presentation/soutenance.pptx`](presentation/soutenance.pptx) · fiche [`docs/soutenance.md`](docs/soutenance.md) · sortie attendue de chaque script : [`docs/sortie_reference.txt`](docs/sortie_reference.txt)
- Plan : [`docs/PLAN.md`](docs/PLAN.md) · décisions : [`docs/decisions/`](docs/decisions/) · historique : [`CHANGELOG.md`](CHANGELOG.md)

## Démarrage rapide

Prérequis : Docker avec Compose, ~10 Go libres (image ~4,5 Go, base ~3,5 Go, sauvegardes ~1,3 Go).

```bash
docker compose up -d                                   # attendre "DATABASE IS READY TO USE!" (docker logs -f oracle-agence)
docker exec -u root oracle-agence chown oracle:oinstall /backups
docker exec -it oracle-agence bash                     # tout se lance ensuite DANS le conteneur
```

Dans le conteneur, dans l'ordre :

```bash
# 1. Construire
sqlplus / as sysdba @/scripts/01_creer_pdbs.sql        # AGENCE_PDB + SERVICE_PDB
sqlplus / as sysdba @/scripts/02_schema_agence.sql     # 5 tables
sqlplus / as sysdba @/scripts/03_donnees_agence.sql    # 3 220 lignes générées
sqlplus / as sysdba @/scripts/04_securite.sql          # profils, rôles, 3 comptes
sqlplus / as sysdba @/scripts/05_tests_securite.sql    # les ORA- attendues prouvent la sécurité
sqlplus / as sysdba @/scripts/06_plsql.sql             # package, triggers, job
sqlplus / as sysdba @/scripts/07_tests_plsql.sql
sqlplus / as sysdba @/scripts/08_service.sql           # service Comptabilité
sqlplus / as sysdba @/scripts/11_verifier.sql          # photo de vérification (réutilisée partout)

# 2. NOARCHIVELOG : sauvegardes à froid, panne, restauration de toute la base
/scripts/20_sauvegarde_froid_manuelle.sh
rman target / @/scripts/21_sauvegarde_froid_rman.rman
/scripts/22_panne_noarchivelog.sh
/scripts/23_restauration_noarchivelog_manuelle.sh      # ou, après une nouvelle panne 22 :
rman target / @/scripts/24_restauration_noarchivelog_rman.rman

# 3. ARCHIVELOG : sauvegardes à chaud, scénario du sujet 6
sqlplus / as sysdba @/scripts/30_passer_archivelog.sql
/scripts/31_sauvegarde_chaud_manuelle.sh
rman target / @/scripts/32_sauvegarde_chaud_rman.rman
/scripts/09_charge_continue.sh                         # dans un 2e terminal, laisser tourner
/scripts/33_panne_agence.sh                            # AGENCE_PDB perdue, SERVICE_PDB continue
/scripts/34_restauration_pdb_manuelle.sh               # ou, après une nouvelle panne 33 :
rman target / @/scripts/35_restauration_pdb_rman.rman
sqlplus / as sysdba @/scripts/10_continuite.sql        # SERVICE_PDB jamais interrompue
```

Tout recommencer : `docker compose down -v` (supprime la base **et** les sauvegardes).
