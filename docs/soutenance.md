# Fiche de soutenance (10-15 min, démo comprise)

Objectif : montrer **en direct** le scénario du sujet 6 (perte de AGENCE_PDB pendant que SERVICE_PDB travaille, restauration de AGENCE_PDB seule, manuelle puis RMAN) et **raconter** le reste avec les diapositives (`presentation/soutenance.pptx`).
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

## Le jour J : diapositives + deux terminaux

Diapositives : `presentation/soutenance.pptx` (notes de l'orateur sur chaque diapositive : qui parle, combien de temps, quoi dire).
Terminaux : agrandir la police, les deux dans le conteneur (`docker exec -it oracle-agence bash`).

| Temps | Diapositive | Qui | À faire |
|---|---|---|---|
| 0:00-0:15 | 1. Titre | Rabii | se présenter, annoncer le sujet |
| 0:15-1:00 | 2. Ce que demande le sujet | Rabii | les 6 points + la contrainte du sujet 6 |
| 1:00-2:00 | 3. Architecture | Rabii | ce que les PDB partagent, ce qui est propre à chacune |
| 2:00-2:45 | 4. Schéma de l'agence | Yahya | 5 tables, 3 220 lignes, graine fixe |
| 2:45-3:45 | 5. Sécurité | Yahya | profils, rôles emboîtés, erreurs attendues du script 05 |
| 3:45-4:45 | 6. PL/SQL | Yahya | paquetage, curseurs, triggers, job (option : lancer 07 en direct) |
| 4:45-5:45 | 7. Sauvegardes | Rabii | froid/chaud × manuel/RMAN, chiffres mesurés |
| 5:45-6:45 | 8. NOARCHIVELOG | Rabii | toute la CDB s'arrête, marqueur perdu |
| 6:45-11:45 | 9. **Démo en direct** | Rabii puis Yahya | voir ci-dessous |
| 11:45-12:15 | 10. Résultats | Yahya | 0 perte, 2 s d'écart, 5 s / 17 s |
| 12:15-13:15 | 11. Démarche | Yahya | les 7 étapes |
| 13:15-14:00 | 12. NOARCHIVELOG ou ARCHIVELOG | Yahya | tableau + manuel vs RMAN |
| 14:00 | 13. Merci, questions | les deux | Rabii : sauvegarde/restauration ; Yahya : schéma, sécurité, PL/SQL |

Diapositives 14 à 17 (annexes) : captures de la démo (plan B) et notions clés (RESTORE/RECOVER, BEGIN BACKUP, RESETLOGS) pour les questions.

### La démo (diapositive 9)

| Qui | Terminal 1 | Terminal 2 |
|---|---|---|
| Rabii | — | `/scripts/09_charge_continue.sh` (laisser tourner jusqu'à la fin) |
| Rabii | `/scripts/33_panne_agence.sh` → ORA-01157, AGENCE_PDB MOUNTED, SERVICE_PDB READ WRITE | montrer que « SERVICE_PDB OK » continue |
| Rabii | `/scripts/34_restauration_pdb_manuelle.sh` puis `sqlplus -s / as sysdba @/scripts/11_verifier.sql` → 2 marqueurs | idem |
| Yahya | `/scripts/33_panne_agence.sh` (nouvelle panne) | idem |
| Yahya | `rman target / @/scripts/35_restauration_pdb_rman.rman` puis `11_verifier.sql` → 4 marqueurs | Ctrl+C |
| Yahya | `sqlplus -s / as sysdba @/scripts/10_continuite.sql` → écart max ~2 s, « OK » | — |

Phrases clés à dire :
- 33 : « Le `rm` ne déclenche rien tout de suite : Linux garde les fichiers supprimés tant qu'Oracle les a ouverts. On ferme donc la PDB comme un crash. »
- 34 : « RESTAURER remet de vieilles copies ; RÉCUPÉRER rejoue les archives puis le redo en ligne. Le marqueur 1 ne se trouvait que dans une archive, le marqueur 2 que dans le redo en ligne : les deux reviennent, donc récupération complète. »
- 35 : « RMAN sait, grâce au fichier de contrôle, quelle sauvegarde et quelles archives utiliser : trois commandes. »
- Fin : « En NOARCHIVELOG, la même panne arrête toute la CDB et on perd tout depuis la dernière sauvegarde. »

## Plan B

- Un script échoue en direct → passer aux diapositives d'annexe 14 à 16 (captures de la démo) ou à `docs/sortie_reference.txt`, et continuer.
- Base dans un état bizarre → `sqlplus / as sysdba` puis `SHUTDOWN ABORT` / `STARTUP` ; si AGENCE_PDB reste MOUNTED, lancer 35 (RMAN).
- Docker indisponible → dérouler la démo à l'oral avec les diapositives d'annexe.
