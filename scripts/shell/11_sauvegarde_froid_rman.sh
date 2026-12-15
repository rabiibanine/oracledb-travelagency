#!/usr/bin/env bash
# =============================================================================
# 11_sauvegarde_froid_rman.sh : sauvegarde À FROID de la CDB avec RMAN.
#
# Prend d'abord la photographie de référence des données, puis exécute
# scripts/rman/10_sauvegarde_froid.rman (SHUTDOWN, STARTUP MOUNT, BACKUP
# DATABASE compressé, fichier de contrôle, SPFILE, OPEN).
# Usage    : ./scripts/shell/11_sauvegarde_froid_rman.sh
# Résultat : backups/rman/froid/ (pièces RMAN) + etat_*.txt ; journal dans backups/logs/
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
docker exec "$CONTAINER" bash -c "rm -rf $BACKUPS_CT/rman/froid && mkdir -p $BACKUPS_CT/rman/froid && chmod 777 $BACKUPS_CT/rman/froid"
echo ">> Photographie des données (référence)"
etat_donnees "$BACKUPS_HOST/rman/froid/etat_agence.txt"  AGENCE_PDB  AGENCE_APP
etat_donnees "$BACKUPS_HOST/rman/froid/etat_service.txt" SERVICE_PDB SERVICE_APP

echo ">> Sauvegarde RMAN à froid"
debut=$(date +%s)
rman_script rman/10_sauvegarde_froid.rman
attendre_base
echo ">> Terminé en $(( $(date +%s) - debut )) s. Taille : $(docker exec "$CONTAINER" du -sh $BACKUPS_CT/rman/froid | cut -f1)"
