#!/usr/bin/env bash
# =============================================================================
# 13_restauration_noarchivelog_manuelle.sh : restauration NON ARCHIVÉE manuelle.
#
# En NOARCHIVELOG, les redo logs déjà réutilisés sont perdus : on ne peut pas
# "rejouer" les modifications. On remet donc TOUS les fichiers (données,
# contrôle, redo) de la sauvegarde à froid : la base revient exactement à
# l'instant de la sauvegarde. Les modifications postérieures (marqueur) sont
# PERDUES : c'est la limite de ce mode.
#
# Étapes : SHUTDOWN ABORT, extraction de cdb.tar.gz à la place des fichiers,
#          STARTUP, comparaison avec la photographie prise à la sauvegarde.
# Prérequis : 10_sauvegarde_froid_manuelle.sh
# Usage     : ./scripts/shell/13_restauration_noarchivelog_manuelle.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

SAUV_CT="$BACKUPS_CT/froid/manuel"
SAUV_HOTE="$BACKUPS_HOST/froid/manuel"
[[ -f "$SAUV_HOTE/date_sauvegarde.txt" ]] || { echo "Pas de sauvegarde à froid manuelle"; exit 1; }
echo ">> Sauvegarde utilisée : $(cat "$SAUV_HOTE/date_sauvegarde.txt")"

echo ">> 1. Arrêt de l'instance (SHUTDOWN ABORT)"
sysdba_sql "SHUTDOWN ABORT"

echo ">> 2. Remise en place de tous les fichiers de la sauvegarde"
debut=$(date +%s)
docker exec "$CONTAINER" tar -xzPf "$SAUV_CT/cdb.tar.gz"
echo "   $(wc -l < "$SAUV_HOTE/liste_fichiers.txt") fichiers restaurés en $(( $(date +%s) - debut )) s"

echo ">> 3. Démarrage"
sysdba_sql "STARTUP" | grep -E "opened|ORA-" || true
attendre_base
etat_pdbs

echo ">> 4. Vérification des données"
etat_donnees "$SAUV_HOTE/etat_agence_apres.txt"  AGENCE_PDB  AGENCE_APP
etat_donnees "$SAUV_HOTE/etat_service_apres.txt" SERVICE_PDB SERVICE_APP
comparer_etats "$SAUV_HOTE/etat_agence.txt"  "$SAUV_HOTE/etat_agence_apres.txt"
comparer_etats "$SAUV_HOTE/etat_service.txt" "$SAUV_HOTE/etat_service_apres.txt"
echo ">> Marqueurs présents : $(compter_marqueurs) (attendu 0 : en NOARCHIVELOG, ce qui suit la sauvegarde est perdu)"
