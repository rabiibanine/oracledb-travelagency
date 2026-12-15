#!/usr/bin/env bash
# =============================================================================
# 26_verifier_restauration_pdb.sh : vérifications après restauration de AGENCE_PDB.
#
#   1. état des PDB (AGENCE_PDB et SERVICE_PDB en READ WRITE)
#   2. aucun fichier à récupérer (V$RECOVER_FILE vide), fichiers ONLINE
#   3. données identiques à la photographie prise JUSTE AVANT la panne
#      => restauration COMPLÈTE : rien n'est perdu
#   4. marqueurs présents (insérés après la sauvegarde)
#   5. continuité de SERVICE_PDB depuis le lancement de 06_charge_continue.sh
# Usage : ./scripts/shell/26_verifier_restauration_pdb.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

echo ">> 1. État des PDB"
etat_pdbs
echo ">> 2. Fichiers à récupérer (doit être vide) et état des fichiers de AGENCE_PDB"
sysdba_sql "SET LINESIZE 150 FEEDBACK OFF
COLUMN name FORMAT A55
SELECT COUNT(*) AS fichiers_a_recuperer FROM v\$recover_file;
SELECT d.file#, d.name, d.status FROM v\$datafile d JOIN v\$pdbs p ON p.con_id = d.con_id
WHERE p.name = 'AGENCE_PDB' ORDER BY d.file#;"
echo ">> 3. Données comparées à la photographie d'avant la panne"
etat_donnees "$BACKUPS_HOST/etat_apres_restauration.txt" AGENCE_PDB AGENCE_APP
comparer_etats "$BACKUPS_HOST/etat_avant_panne.txt" "$BACKUPS_HOST/etat_apres_restauration.txt"
echo ">> 4. Marqueurs présents : $(compter_marqueurs) (insérés APRÈS la sauvegarde : ils doivent être là)"
echo ">> 5. Continuité de SERVICE_PDB depuis le début de la charge continue"
if [[ -f "$BACKUPS_HOST/charge_debut.txt" ]]; then
  secondes=$(( $(date +%s) - $(cat "$BACKUPS_HOST/charge_debut.txt") ))
else
  secondes=900
fi
sql_sysdba sql/20_service/02_verifier_continuite.sql "$secondes"
