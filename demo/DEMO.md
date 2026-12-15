# Déroulé de la soutenance (10 à 15 min)

Objectif : **12 minutes**. Deux terminaux côte à côte, police agrandie.
- Terminal 1 (gauche) : `./demo/01_demo.sh`
- Terminal 2 (droite) : `./scripts/shell/06_charge_continue.sh 1200` (la comptabilité)

## Avant de passer (10 min avant)

```bash
docker compose up -d                 # si la machine a redémarré
./demo/00_preparer_demo.sh           # ARCHIVELOG, sauvegardes à chaud fraîches, contrôles (~1 min)
```
Ouvrir `report/rapport.pdf` dans un onglet (secours) et `demo/sortie_reference.txt` (exécution enregistrée, si la démonstration en direct échoue).

## Déroulé

| Temps | Qui | Écran | À dire |
|---|---|---|---|
| 0:00–1:30 | Rabii | rapport, section 2 | Sujet 6, architecture : une CDB, `AGENCE_PDB` et `SERVICE_PDB`, Docker, dossiers séparés pour données / sauvegardes / archives |
| 1:30–2:30 | Rabii | Étape 1 | `log_mode = ARCHIVELOG`, deux PDB ouvertes, fichiers de chaque PDB dans leur dossier |
| 2:30–3:30 | Yahya | Étape 2 | 6 tables, 7 715 lignes générées avec une graine fixe, 5 contrôles de cohérence OK |
| 3:30–4:30 | Rabii | Étape 3 | 3 profils, rôles emboîtés, quota 20 Mo ; 17 tests réels (ORA-01031, ORA-02391, ORA-01536, ORA-28000…) |
| 4:30–5:30 | Yahya | Étape 4 | Paquetage : réservation, montant calculé, places mises à jour par déclencheur, audit, surréservation refusée, ROLLBACK |
| 5:30–6:00 | Rabii | Terminal 2 | **Lancer la charge** (si pas déjà fait) : une ligne `SERVICE_PDB OK` par seconde |
| 6:00–7:30 | Rabii | Étape 5 | Activité après la sauvegarde, suppression des fichiers, `ORA-01157`. **Montrer le terminal 2 : la comptabilité continue.** |
| 7:30–9:30 | Yahya | Étape 6 | `RESTORE` / `RECOVER PLUGGABLE DATABASE` : archives appliquées, PDB ouverte en ~20 s ; vérifications : données identiques à l'avant-panne, marqueurs présents, écart max ~1 s |
| 9:30–11:00 | Yahya | rapport, section 10 | Démarche de gestion des pannes ; encadré NOARCHIVELOG / ARCHIVELOG (en NOARCHIVELOG toute la CDB tombe et on perd tout depuis la sauvegarde) |
| 11:00–12:00 | Rabii | rapport, section 11 | Manuel / RMAN, difficultés, conclusion |

La restauration **manuelle** n'est pas rejouée en direct (gain de temps) : la montrer dans le rapport (section 9.2) ou, si le jury la demande, relancer `./demo/01_demo.sh manuelle` après `./demo/00_preparer_demo.sh`.

## Si quelque chose échoue

- **La base ne répond pas** : `docker compose up -d`, attendre `>> Base prête.` (`./scripts/shell/03_...` non nécessaire).
- **La restauration RMAN échoue** : lancer `./scripts/shell/24_restauration_pdb_manuelle.sh` (elle utilise la sauvegarde manuelle, indépendante de RMAN).
- **Tout échoue** : présenter `demo/sortie_reference.txt`, l'exécution complète enregistrée le 15/12/2026.

## Questions probables

Voir la section « Questions » des guides 05 et 06 (`docs/walkthroughs/fr/`). Les plus probables :
- Pourquoi ARCHIVELOG est-il indispensable pour restaurer une seule PDB ?
- Que fait `BEGIN BACKUP` ? Pourquoi RMAN n'en a pas besoin ?
- Pourquoi la suppression des fichiers n'a-t-elle pas provoqué d'erreur immédiate ?
- Pourquoi `RESETLOGS` en NOARCHIVELOG mais pas ici ?
- Comment prouvez-vous qu'aucune donnée n'a été perdue ?
