#!/bin/bash
# =============================================================================
# 34_restauration_pdb_manuelle.sh : restauration COMPLÈTE et MANUELLE de la
# seule AGENCE_PDB. La racine et SERVICE_PDB restent ouvertes tout du long.
#
#   1. RESTAURER  : remettre les fichiers de la sauvegarde à chaud (script 31).
#                   Ils sont "en retard" : ils datent de la sauvegarde.
#   2. RÉCUPÉRER  : RECOVER DATABASE, lancé DANS la PDB, rejoue sur ses fichiers
#                   les archives (/backups/arch) puis le redo en ligne, jusqu'au
#                   dernier COMMIT. AUTOMATIC = sans demander chaque archive.
#   3. OUVRIR     : la PDB revient, sans aucune perte.
#
# Prérequis : 31_sauvegarde_chaud_manuelle.sh, puis la panne (33).
# Lancer    : docker exec -it oracle-agence /scripts/34_restauration_pdb_manuelle.sh
# Après     : sqlplus / as sysdba @/scripts/11_verifier.sql   (les 2 MARQUEUR sont là)
#             sqlplus / as sysdba @/scripts/10_continuite.sql (SERVICE_PDB jamais arrêtée)
# =============================================================================
set -euo pipefail

echo ">> 1. Restauration des fichiers de AGENCE_PDB depuis la sauvegarde à chaud"
cd /
tar xzvf /backups/chaud_manuelle/agence_pdb.tar.gz

echo ">> 2 et 3. Récupération (archives + redo en ligne) puis ouverture"
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = agence_pdb;
RECOVER AUTOMATIC DATABASE
ALTER PLUGGABLE DATABASE agence_pdb OPEN;
COLUMN name FORMAT A12
SELECT name, open_mode FROM v$pdbs;
EOF
