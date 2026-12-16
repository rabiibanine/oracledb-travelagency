#!/bin/bash
# =============================================================================
# 23_restauration_noarchivelog_manuelle.sh : restauration NON ARCHIVÉE, manuelle.
#
# En NOARCHIVELOG, les redo logs déjà réutilisés sont perdus : impossible de
# "rejouer" les modifications faites depuis la sauvegarde. On remet donc TOUS
# les fichiers de la sauvegarde à froid (données, contrôle, redo) : la base
# revient EXACTEMENT à l'instant de la sauvegarde. Le MARQUEUR est perdu.
#
# Prérequis : 20_sauvegarde_froid_manuelle.sh, puis une panne (22).
# Lancer    : docker exec -it oracle-agence /scripts/23_restauration_noarchivelog_manuelle.sh
# Après     : sqlplus / as sysdba @/scripts/11_verifier.sql
#             => même état qu'à la sauvegarde, aucun MARQUEUR.
# =============================================================================
set -euo pipefail

echo ">> 1. Arrêt de l'instance"
sqlplus -s / as sysdba <<'EOF'
SHUTDOWN ABORT
EOF

echo ">> 2. Remise en place de TOUS les fichiers de la sauvegarde"
cd /
time tar xzf /backups/froid_manuelle/cdb.tar.gz

echo ">> 3. Démarrage"
sqlplus -s / as sysdba <<'EOF'
STARTUP
COLUMN name FORMAT A12
SELECT name, open_mode FROM v$pdbs;
EOF
