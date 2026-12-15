#!/usr/bin/env bash
# =============================================================================
# 07_verifier_continuite.sh : vérifie l'absence d'interruption de SERVICE_PDB
# sur les N dernières minutes (table HEARTBEAT).
# Usage    : ./scripts/shell/07_verifier_continuite.sh [minutes]   (défaut 15)
# Résultat : "OK : aucune interruption (écart <= 10 s)"
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"
sql_sysdba sql/20_service/02_verifier_continuite.sql "$(( ${1:-15} * 60 ))"
