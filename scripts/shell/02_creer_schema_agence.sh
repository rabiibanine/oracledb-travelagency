#!/usr/bin/env bash
# =============================================================================
# 02_creer_schema_agence.sh : crée le schéma AGENCE_APP, génère les données
# et lance les contrôles (phase 1).
#
# Prérequis : base démarrée et PDB créées (01_creer_pdbs.sh).
# Usage     : ./scripts/shell/02_creer_schema_agence.sh
# Résultat  : 6 tables, ~6 850 lignes, tous les contrôles à OK.
# ATTENTION : recrée les tables, les données existantes de AGENCE_APP sont perdues.
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
sql_sysdba sql/10_agence/00_creer_proprietaire.sql
sql_sysdba sql/10_agence/01_creer_tables.sql
sql_sysdba sql/10_agence/02_generer_donnees.sql
sql_sysdba sql/10_agence/03_verifier_donnees.sql
