#!/usr/bin/env bash
# =============================================================================
# 05_creer_plsql.sh : automatisation PL/SQL de l'agence (phase 3) puis tests.
#
# Crée le package PKG_AGENCE (+ table RAPPORTS_MENSUELS), les triggers, le job
# planifié, redonne les droits aux rôles, puis lance les tests en tant que
# AGENCE_DEV.
# Prérequis : phases 1 et 2 (schéma, données, comptes).
# Usage     : ./scripts/shell/05_creer_plsql.sh
# Résultat  : "Tous les tests PL/SQL sont passés."
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
sql_sysdba sql/10_agence/20_creer_package.sql
sql_sysdba sql/10_agence/21_creer_triggers.sql
sql_sysdba sql/10_agence/22_creer_job.sql
sql_sysdba sql/10_agence/11_creer_roles.sql      # EXECUTE sur le package, SELECT sur RAPPORTS_MENSUELS
echo
echo "=== Tests PL/SQL (compte AGENCE_DEV) ==="
sql_utilisateur agence_dev "${AGENCE_DEV_PASSWORD:?}" agence_pdb sql/10_agence/23_tester_plsql.sql \
  | tee /dev/stderr | grep -q "Tous les tests PL/SQL sont passés"
