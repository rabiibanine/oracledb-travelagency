#!/usr/bin/env bash
# =============================================================================
# 00_preparer_demo.sh : met la base dans l'état voulu AVANT la soutenance.
#
#   1. base démarrée, PDB ouvertes
#   2. mode ARCHIVELOG (le scénario du sujet 6 en a besoin)
#   3. nettoyage : anciennes archives et sauvegardes à chaud (place disque)
#   4. sauvegardes à chaud fraîches de AGENCE_PDB : manuelle puis RMAN
#   5. contrôle : données cohérentes, tests PL/SQL
# Durée : environ 2 minutes. À lancer 10 minutes avant de passer.
# Usage : ./demo/00_preparer_demo.sh
# =============================================================================
set -euo pipefail
SHELL_DIR="$(cd "$(dirname "$0")/../scripts/shell" && pwd)"
source "$SHELL_DIR/env.sh"

attendre_base
if ! sysdba_sql "ARCHIVE LOG LIST" | grep -q "Archive Mode"; then
  "$SHELL_DIR/20_passer_archivelog.sh"
fi

echo ">> Nettoyage des anciennes archives (de nouvelles sauvegardes vont être prises)"
docker exec -i "$CONTAINER" rman target / <<'RMAN' | grep -E "deleted|Deleted|objects" || true
CROSSCHECK BACKUP;
CROSSCHECK ARCHIVELOG ALL;
DELETE NOPROMPT EXPIRED BACKUP;
DELETE NOPROMPT ARCHIVELOG ALL;
RMAN

"$SHELL_DIR/21_sauvegarde_chaud_manuelle.sh" | tail -2
"$SHELL_DIR/22_sauvegarde_chaud_rman.sh" | tail -1

echo ">> Contrôles"
sql_sysdba sql/10_agence/03_verifier_donnees.sql | grep -E "OK|ERREUR" | head -8
etat_pdbs
df -h "$BACKUPS_HOST" | tail -1 | awk '{print ">> Espace disque libre : " $4}'
echo ">> Prêt pour la démonstration : lancer ./scripts/shell/06_charge_continue.sh 1200 dans un 2e terminal, puis ./demo/01_demo.sh"
