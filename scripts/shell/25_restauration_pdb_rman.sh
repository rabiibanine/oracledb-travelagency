#!/usr/bin/env bash
# =============================================================================
# 25_restauration_pdb_rman.sh : restauration COMPLÈTE de la seule AGENCE_PDB
# avec RMAN (RESTORE / RECOVER PLUGGABLE DATABASE), le reste restant ouvert.
#
# Prérequis : 22_sauvegarde_chaud_rman.sh puis 23_panne_pdb_agence.sh
# Usage     : ./scripts/shell/25_restauration_pdb_rman.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

debut=$(date +%s)
echo ">> 1. AGENCE_PDB fermée, le reste de la CDB ouvert"
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb CLOSE ABORT;" >/dev/null || true
etat_pdbs

echo ">> 2. RMAN : RESTORE + RECOVER PLUGGABLE DATABASE agence_pdb"
rman_script rman/21_restauration_pdb.rman | grep -vE "^$" | grep -vE "^(using|allocated|channel ORA_DISK_1: SID)" | tail -25
echo ">> Restauration RMAN terminée en $(( $(date +%s) - debut )) s"
echo
"$(dirname "$0")/26_verifier_restauration_pdb.sh"
