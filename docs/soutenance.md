# Fiche de soutenance (10-15 min, démo comprise)

Objectif : montrer **en direct** le scénario du sujet 6 (perte de AGENCE_PDB pendant que SERVICE_PDB travaille, restauration de AGENCE_PDB seule, manuelle puis RMAN) et **raconter** le reste avec le rapport.
Explications détaillées de chaque étape : `docs/walkthroughs/fr/guide.md`. Sortie attendue de chaque script : `docs/sortie_reference.txt`.

## Avant la soutenance (la veille)

Préparer la base jusqu'à l'état « ARCHIVELOG + sauvegardes à chaud faites » :
```bash
docker compose up -d                       # attendre DATABASE IS READY TO USE! (docker logs -f oracle-agence)
docker exec -u root oracle-agence chown oracle:oinstall /backups
docker exec -it oracle-agence bash
# dans le conteneur :
for s in 01_creer_pdbs 02_schema_agence 03_donnees_agence 04_securite 06_plsql 08_service; do sqlplus -s / as sysdba @/scripts/$s.sql; done
/scripts/20_sauvegarde_froid_manuelle.sh
rman target / @/scripts/21_sauvegarde_froid_rman.rman
sqlplus / as sysdba @/scripts/30_passer_archivelog.sql
/scripts/31_sauvegarde_chaud_manuelle.sh
rman target / @/scripts/32_sauvegarde_chaud_rman.rman
```
Puis une répétition complète de la démo ci-dessous (33 → 34, 33 → 35). Après la répétition, relancer 31 et 32 pour repartir de sauvegardes fraîches.

## Le jour J : deux terminaux

Agrandir la police. Les deux dans le conteneur : `docker exec -it oracle-agence bash`.

| Temps | Qui parle | Terminal 1 | Terminal 2 |
|---|---|---|---|
| 0:00-2:00 | Rabii | — (diapo/rapport : sujet, architecture CDB + 2 PDB, modèle de données) | — |
| 2:00-4:00 | Yahya | `sqlplus / as sysdba @/scripts/11_verifier.sql` (2 PDB ouvertes, 1000 clients) ; montrer 04 (profils/rôles) et 06 (package, triggers) dans l'éditeur | — |
| 4:00-5:00 | Yahya | `sqlplus -s / as sysdba @/scripts/07_tests_plsql.sql` (trigger d'audit, ORA-20011, curseurs) | — |
| 5:00-5:30 | Rabii | — | `/scripts/09_charge_continue.sh` (laisser tourner jusqu'à la fin) |
| 5:30-7:00 | Rabii | `/scripts/33_panne_agence.sh` → montrer ORA-01157, AGENCE_PDB MOUNTED, SERVICE_PDB READ WRITE | montrer que les lignes « SERVICE_PDB OK » continuent |
| 7:00-8:30 | Rabii | `/scripts/34_restauration_pdb_manuelle.sh` puis `sqlplus -s / as sysdba @/scripts/11_verifier.sql` → 2 marqueurs revenus | idem |
| 8:30-9:00 | Yahya | `/scripts/33_panne_agence.sh` (nouvelle panne) | idem |
| 9:00-10:30 | Yahya | `rman target / @/scripts/35_restauration_pdb_rman.rman` puis `11_verifier.sql` → 4 marqueurs | Ctrl+C |
| 10:30-11:00 | Yahya | `sqlplus -s / as sysdba @/scripts/10_continuite.sql` → écart max ~2 s, « OK » | — |
| 11:00-13:00 | Rabii | — (rapport : phase NOARCHIVELOG 22-24 avec captures, tableau NOARCHIVELOG/ARCHIVELOG, démarche de gestion des pannes) | — |
| 13:00-15:00 | les deux | questions (voir section 8 du guide) | — |

Phrases clés à dire :
- 33 : « Le `rm` ne déclenche rien tout de suite : Linux garde les fichiers supprimés tant qu'Oracle les a ouverts. On ferme donc la PDB comme un crash. »
- 34 : « RESTAURER remet de vieilles copies ; RÉCUPÉRER rejoue les archives puis le redo en ligne. Le marqueur 1 ne se trouvait que dans une archive, le marqueur 2 que dans le redo en ligne : les deux reviennent, donc récupération complète. »
- 35 : « RMAN sait, grâce au fichier de contrôle, quelle sauvegarde et quelles archives utiliser : trois commandes. »
- Fin : « En NOARCHIVELOG, la même panne arrête toute la CDB et on perd tout depuis la dernière sauvegarde. »

## Plan B

- Un script échoue en direct → montrer la sortie correspondante dans `docs/sortie_reference.txt` et continuer.
- Base dans un état bizarre → `sqlplus / as sysdba` puis `SHUTDOWN ABORT` / `STARTUP` ; si AGENCE_PDB reste MOUNTED, lancer 35 (RMAN).
- Docker indisponible → dérouler la démo à l'oral avec les captures du rapport et `sortie_reference.txt`.
