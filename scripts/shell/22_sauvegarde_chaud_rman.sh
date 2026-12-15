#!/usr/bin/env bash
# =============================================================================
# 22_sauvegarde_chaud_rman.sh : sauvegarde À CHAUD de AGENCE_PDB avec RMAN
# (BACKUP PLUGGABLE DATABASE ... PLUS ARCHIVELOG), base ouverte.
# Prérequis : ARCHIVELOG.
# Usage     : ./scripts/shell/22_sauvegarde_chaud_rman.sh
# Résultat  : backups/rman/chaud/ + photographie de référence
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
docker exec "$CONTAINER" bash -c "rm -rf $BACKUPS_CT/rman/chaud && mkdir -p $BACKUPS_CT/rman/chaud $BACKUPS_CT/rman/autobackup && chmod 777 $BACKUPS_CT/rman/chaud"
etat_donnees "$BACKUPS_HOST/rman/chaud/etat_agence.txt" AGENCE_PDB AGENCE_APP
debut=$(date +%s)
rman_script rman/20_sauvegarde_chaud_pdb.rman | grep -vE "^$" | tail -20
echo ">> Terminé en $(( $(date +%s) - debut )) s. Taille : $(docker exec "$CONTAINER" du -sh $BACKUPS_CT/rman/chaud | cut -f1)"
