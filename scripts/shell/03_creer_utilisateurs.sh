#!/usr/bin/env bash
# =============================================================================
# 03_creer_utilisateurs.sh : profils, rôles et comptes de AGENCE_PDB (phase 2).
#
# Prérequis : schéma AGENCE_APP créé (02_creer_schema_agence.sh), mots de passe
#             AGENCE_*_PASSWORD définis dans .env.
# Usage     : ./scripts/shell/03_creer_utilisateurs.sh
# Résultat  : 3 profils, 3 rôles, 3 comptes ; récapitulatif affiché.
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
sql_sysdba sql/10_agence/10_creer_profils.sql
sql_sysdba sql/10_agence/11_creer_roles.sql
sql_sysdba sql/10_agence/12_creer_utilisateurs.sql \
  "${AGENCE_ADMIN_PASSWORD:?définir AGENCE_ADMIN_PASSWORD dans .env}" \
  "${AGENCE_DEV_PASSWORD:?définir AGENCE_DEV_PASSWORD dans .env}" \
  "${AGENCE_LECTEUR_PASSWORD:?définir AGENCE_LECTEUR_PASSWORD dans .env}"
