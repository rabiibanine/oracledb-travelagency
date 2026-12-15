#!/usr/bin/env bash
# =============================================================================
# 12_panne_noarchivelog.sh : simule la perte des fichiers de AGENCE_PDB alors
# que la base est en NOARCHIVELOG (phase 5).
#
# Étapes : 1. insère un MARQUEUR (modification postérieure à la sauvegarde)
#          2. SHUTDOWN ABORT (arrêt brutal, comme une panne)
#          3. suppression des fichiers de données de AGENCE_PDB
#          4. STARTUP : après un arrêt brutal, Oracle doit faire une récupération
#             d'instance qui a besoin de TOUS les fichiers : la CDB reste MONTÉE
#             et ne s'ouvre pas (ORA-01157), SERVICE_PDB est donc aussi arrêtée
#          5. affiche l'erreur (ORA-01157 / ORA-01110) et V$RECOVER_FILE
# Prérequis : une sauvegarde à froid (10_ ou 11_) ; base en NOARCHIVELOG.
# Usage     : ./scripts/shell/12_panne_noarchivelog.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
echo ">> 1. Modification après la sauvegarde"
inserer_marqueur

echo ">> 2. Arrêt brutal (SHUTDOWN ABORT)"
sysdba_sql "SHUTDOWN ABORT"

echo ">> 3. PANNE : suppression des fichiers de données de AGENCE_PDB"
docker exec "$CONTAINER" bash -c "ls -l $ORADATA_CT/XE/AGENCE_PDB/*.dbf; rm -f $ORADATA_CT/XE/AGENCE_PDB/*.dbf"

echo ">> 4. Redémarrage"
sysdba_sql "STARTUP" | grep -E "opened|mounted|ORA-" || true
etat_pdbs

echo ">> 5. Diagnostic"
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb OPEN;" | grep -E "ORA-" || true
sysdba_sql "SET LINESIZE 150
COLUMN error FORMAT A20
SELECT file#, online_status, error FROM v\$recover_file;"
echo ">> La CDB reste montée : AGENCE_PDB (et donc tout le reste) est inutilisable."
echo "   En NOARCHIVELOG, il faut restaurer TOUTE la base"
echo "   depuis la dernière sauvegarde à froid (13_ manuelle ou 14_ RMAN)."
