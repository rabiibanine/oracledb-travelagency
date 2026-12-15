#!/usr/bin/env bash
# =============================================================================
# 24_restauration_pdb_manuelle.sh : restauration COMPLÈTE MANUELLE de la seule
# AGENCE_PDB (ARCHIVELOG), pendant que la CDB et SERVICE_PDB restent ouvertes.
#
# Étapes : 1. la PDB est fermée (MOUNTED) ; la racine et SERVICE_PDB tournent
#          2. RESTAURATION : remise en place des fichiers de la sauvegarde à
#             chaud manuelle (uniquement ceux de AGENCE_PDB)
#          3. RÉCUPÉRATION : RECOVER DATAFILE (SQL*Plus) applique les archives
#             depuis la sauvegarde, puis le redo en ligne => aucune perte
#          4. ouverture de la PDB
#          5. vérifications (26_verifier_restauration_pdb.sh)
# Prérequis : 21_sauvegarde_chaud_manuelle.sh puis 23_panne_pdb_agence.sh
# Usage     : ./scripts/shell/24_restauration_pdb_manuelle.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

SAUV_CT="$BACKUPS_CT/chaud/manuel"
echo ">> Sauvegarde utilisée : $(cat "$BACKUPS_HOST/chaud/manuel/date_sauvegarde.txt")"
debut=$(date +%s)

echo ">> 1. AGENCE_PDB fermée, le reste de la CDB ouvert"
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb CLOSE ABORT;" >/dev/null || true
etat_pdbs

echo ">> 2. Restauration des fichiers de AGENCE_PDB depuis la sauvegarde à chaud"
docker exec "$CONTAINER" tar -xzPvf "$SAUV_CT/agence_pdb.tar.gz" | sed 's/^/   /'

FICHIERS=$(docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba \
  @"$SCRIPTS_CT/sql/90_verif/02_fichiers_pdb.sql" AGENCE_PDB | grep -o '[0-9,]\+' | head -1)
echo ">> 3. Récupération : RECOVER AUTOMATIC DATAFILE $FICHIERS"
# AUTOMATIC : SQL*Plus prend lui-même les archives dans /backups/arch, puis le
# redo en ligne, sans demander chaque fichier.
sysdba_sql "RECOVER AUTOMATIC DATAFILE $FICHIERS" | grep -vE "^$" | sed 's/^/   /'

echo ">> 4. Ouverture de AGENCE_PDB"
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb OPEN;" | grep -E "altered|ORA-"
echo ">> Restauration manuelle terminée en $(( $(date +%s) - debut )) s"
echo
"$(dirname "$0")/26_verifier_restauration_pdb.sh"
