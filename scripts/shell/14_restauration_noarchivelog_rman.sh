#!/usr/bin/env bash
# =============================================================================
# 14_restauration_noarchivelog_rman.sh : restauration NON ARCHIVÉE avec RMAN.
#
# Exécute scripts/rman/11_restauration_noarchivelog.rman (RESTORE CONTROLFILE,
# RESTORE DATABASE, RECOVER NOREDO, OPEN RESETLOGS) puis compare les données
# avec la photographie prise lors de la sauvegarde RMAN à froid.
# Prérequis : 11_sauvegarde_froid_rman.sh
# Usage     : ./scripts/shell/14_restauration_noarchivelog_rman.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

SAUV_HOTE="$BACKUPS_HOST/rman/froid"
[[ -f "$SAUV_HOTE/etat_agence.txt" ]] || { echo "Pas de sauvegarde RMAN à froid"; exit 1; }

echo ">> Restauration RMAN (NOARCHIVELOG)"
debut=$(date +%s)
rman_script rman/11_restauration_noarchivelog.rman | grep -vE "^$" | tail -25
echo "   terminé en $(( $(date +%s) - debut )) s"
attendre_base
etat_pdbs

echo ">> Vérification des données"
etat_donnees "$SAUV_HOTE/etat_agence_apres.txt"  AGENCE_PDB  AGENCE_APP
etat_donnees "$SAUV_HOTE/etat_service_apres.txt" SERVICE_PDB SERVICE_APP
comparer_etats "$SAUV_HOTE/etat_agence.txt"  "$SAUV_HOTE/etat_agence_apres.txt"
comparer_etats "$SAUV_HOTE/etat_service.txt" "$SAUV_HOTE/etat_service_apres.txt"
echo ">> Marqueurs présents : $(compter_marqueurs) (attendu 0 : en NOARCHIVELOG, ce qui suit la sauvegarde est perdu)"
