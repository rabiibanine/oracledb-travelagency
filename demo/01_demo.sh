#!/usr/bin/env bash
# =============================================================================
# 01_demo.sh : démonstration guidée de la soutenance (≈ 8 minutes d'écran).
#
# Chaque étape affiche un titre, attend Entrée, puis lance le script du projet.
# Prérequis : ./demo/00_preparer_demo.sh, et dans un 2e terminal :
#             ./scripts/shell/06_charge_continue.sh 1200
# Usage     : ./demo/01_demo.sh            (restauration RMAN, la plus courte)
#             ./demo/01_demo.sh manuelle   (restauration manuelle à la place)
#             DEMO_AUTO=1 ./demo/01_demo.sh  (sans pauses, pour répéter)
# =============================================================================
set -euo pipefail
SHELL_DIR="$(cd "$(dirname "$0")/../scripts/shell" && pwd)"
DEMO_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SHELL_DIR/env.sh"
MODE="${1:-rman}"

etape() {
  printf '\n\033[1;34m========== %s ==========\033[0m\n' "$1"
  [[ "${DEMO_AUTO:-0}" == 1 ]] || read -rp "(Entrée pour continuer) " _
}

etape "1. Architecture : une CDB, deux PDB, mode ARCHIVELOG"
sql_sysdba sql/00_cdb/03_verifier_architecture.sql | grep -vE "^$" | head -30

etape "2. Données de l'agence : volumes et cohérence"
sql_sysdba sql/10_agence/03_verifier_donnees.sql | grep -vE "^$" | head -25

etape "3. Sécurité : 17 tests avec les vrais comptes"
"$SHELL_DIR/04_tester_securite.sh" | grep -E "^\[|>>"

etape "4. PL/SQL : réservation, déclencheurs, audit (compte AGENCE_DEV)"
# demo/ n'est pas monté dans le conteneur : le script SQL est envoyé sur l'entrée standard
{ printf 'CONNECT agence_dev/"%s"@//localhost:1521/agence_pdb\n' "$AGENCE_DEV_PASSWORD"
  cat "$DEMO_DIR/sql/01_demo_plsql.sql"; } | docker exec -i "$CONTAINER" sqlplus -S -L /nolog

etape "5. PANNE : perte des fichiers de AGENCE_PDB (regarder le terminal de la comptabilité)"
"$SHELL_DIR/23_panne_pdb_agence.sh"

if [[ "$MODE" == manuelle ]]; then
  etape "6. Restauration MANUELLE de la seule AGENCE_PDB"
  "$SHELL_DIR/24_restauration_pdb_manuelle.sh"
else
  etape "6. Restauration RMAN de la seule AGENCE_PDB"
  "$SHELL_DIR/25_restauration_pdb_rman.sh"
fi

etape "Fin : AGENCE_PDB restaurée sans perte, SERVICE_PDB jamais interrompue"
etat_pdbs
