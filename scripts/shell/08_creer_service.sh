#!/usr/bin/env bash
# =============================================================================
# 08_creer_service.sh : crée le schéma Comptabilité de SERVICE_PDB (phase 4).
# Prérequis : PDB créées (01_creer_pdbs.sh), COMPTA_PASSWORD dans .env.
# Usage     : ./scripts/shell/08_creer_service.sh
# Résultat  : 20 comptes, 2 000 écritures, table HEARTBEAT vide.
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"
attendre_base
sql_sysdba sql/20_service/00_creer_schema_compta.sql "${COMPTA_PASSWORD:?définir COMPTA_PASSWORD dans .env}"
