# Guide 07 : Le rapport (phase 7)

> Version anglaise : [`../en/07-report.md`](../en/07-report.md)
> Livrable : *« un rapport de 10 à 15 pages »*. Résultat : `report/rapport.pdf`, 15 pages (page de titre et table des matières comprises).

## 1. Fichiers

| Fichier | Rôle |
|---|---|
| `report/rapport.tex` | Tout le rapport, en français |
| `report/rapport.pdf` | Version compilée, versionnée (c'est le livrable) |
| `report/build.sh` | Lance XeLaTeX deux fois (la 2e passe remplit la table des matières) |
| `report/fonts/` | Plus Jakarta Sans (titres) et Inter (texte), avec leurs licences OFL |

## 2. Compilation

```bash
./report/build.sh
```

Nécessite TeX Live avec `xelatex`, `fontspec` et `babel-french` (Arch : `texlive-xetex`, `texlive-langfrench`). Aucune police à installer : elles sont chargées depuis `report/fonts/` par leur chemin. En cas d'erreur, lire `report/rapport.log`.

## 3. Plan

1. Introduction : le sujet et ce qui a été livré
2. Environnement et architecture : choix de l'image Docker, dossiers montés, tableau CDB / PDB, pourquoi XEPDB1 a été supprimée
3. Schéma et données de l'agence : les 6 tables, générateur à graine fixe, contrôles de cohérence
4. Utilisateurs, rôles, profils : tableau des profils, rôles emboîtés, quotas, les 17 tests de sécurité
5. PL/SQL : paquetage, curseurs, déclencheurs, tâche planifiée, 19 tests
6. PDB de service et charge continue : HEARTBEAT et mesure des écarts
7. Stratégie de sauvegarde : vérification par photographie + marqueur, à froid manuelle / RMAN, ARCHIVELOG, à chaud manuelle / RMAN, tailles et durées mesurées
8. Restauration NOARCHIVELOG : toute la CDB arrêtée, toute la CDB restaurée, marqueur perdu
9. Scénario du sujet 6 : seule AGENCE_PDB arrêtée, restaurations manuelle et RMAN de la seule PDB, tableau de vérification
10. Démarche de gestion des pannes (point 6 du sujet) + encadré NOARCHIVELOG / ARCHIVELOG
11. Manuel / RMAN, difficultés, conclusion
Annexe : liste des scripts.

## 4. Choix

- Les sorties sont du **texte copié depuis de vraies exécutions** (listings), pas des captures d'écran. Chaque chiffre du rapport (tailles, durées, nombres de lignes, écart de 1,3 s) provient des exécutions décrites dans les guides 05 et 06.
- Polices statiques et non variables (fontspec + XeLaTeX gèrent mal les polices variables). Le gras du texte utilise Inter SemiBold.
- Police du code : Latin Modern Mono, présente dans toute installation TeX.

## 5. À adapter avant le rendu

- Page de titre : logos Université Hassan 1er / ENSA Berrechid (`report/img/`), Génie Informatique, Rabii Banine et Yahya Bachri, encadrés par Pr. Imane Sahmi, année universitaire 2026–2027 (bloc `\begin{titlepage}`).
- Si vous relancez les scénarios et obtenez d'autres durées, mettre à jour les tableaux des sections 7, 8 et 9.
- Si l'enseignant veut des captures d'écran, les listings peuvent être remplacés par des `\includegraphics`.
