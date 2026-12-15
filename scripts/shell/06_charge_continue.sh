#!/usr/bin/env bash
# =============================================================================
# 06_charge_continue.sh : requêtes continues sur SERVICE_PDB (sujet 6).
#
# Toutes les secondes : une connexion COMPTA_USER à SERVICE_PDB, une lecture,
# une écriture comptable et une ligne HEARTBEAT. À lancer dans un second
# terminal AVANT de simuler la panne de AGENCE_PDB, et à laisser tourner
# pendant toute la restauration.
#
# Usage    : ./scripts/shell/06_charge_continue.sh [durée_en_secondes]   (défaut 900)
#            Ctrl+C pour arrêter avant la fin.
# Résultat : une ligne "HH:MI:SS  SERVICE_PDB OK ..." par seconde ; une ligne
#            "ERREUR" si une itération échoue (ce qui ne doit pas arriver).
# Vérifier ensuite : ./scripts/shell/07_verifier_continuite.sh <minutes>
# =============================================================================
set -uo pipefail          # pas de -e : une itération en échec ne doit pas arrêter la boucle
source "$(dirname "$0")/env.sh"

DUREE="${1:-900}"
FIN=$(( $(date +%s) + DUREE ))
echo ">> Charge continue sur SERVICE_PDB pendant ${DUREE}s (Ctrl+C pour arrêter)"
# Heure de début, utilisée par 26_verifier_restauration_pdb.sh pour analyser
# uniquement les battements de cette exécution
date +%s > "$BACKUPS_HOST/charge_debut.txt"
while (( $(date +%s) < FIN )); do
  sortie="$(sql_utilisateur compta_user "${COMPTA_PASSWORD:?}" service_pdb sql/20_service/01_iteration_charge.sql 2>&1)"
  if grep -q "SERVICE_PDB OK" <<<"$sortie"; then
    grep "SERVICE_PDB OK" <<<"$sortie"
  else
    echo "$(date +%T)  ERREUR : $(grep -o 'ORA-[0-9]*.*' <<<"$sortie" | head -1)"
  fi
  sleep 1
done
echo ">> Charge continue terminée."
