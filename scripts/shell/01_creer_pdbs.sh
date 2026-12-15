#!/usr/bin/env bash
# =============================================================================
# 01_creer_pdbs.sh : crée les deux PDB du projet et affiche l'architecture.
#
# Prérequis : conteneur démarré (docker compose up -d), .env rempli.
# Usage     : ./scripts/shell/01_creer_pdbs.sh
# Résultat  : XEPDB1 (inutile) supprimée ; AGENCE_PDB et SERVICE_PDB ouvertes en READ WRITE, chacune avec
#             son tablespace applicatif (TS_AGENCE, TS_SERVICE).
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
sql_sysdba sql/00_cdb/00_supprimer_xepdb1.sql
sql_sysdba sql/00_cdb/01_creer_pdbs.sql "${PDB_ADMIN_PASSWORD:?définir PDB_ADMIN_PASSWORD dans .env}"
sql_sysdba sql/00_cdb/02_creer_tablespaces.sql
sql_sysdba sql/00_cdb/03_verifier_architecture.sql
