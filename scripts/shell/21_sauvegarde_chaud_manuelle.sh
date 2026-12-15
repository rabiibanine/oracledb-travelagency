#!/usr/bin/env bash
# =============================================================================
# 21_sauvegarde_chaud_manuelle.sh : sauvegarde À CHAUD manuelle de AGENCE_PDB.
#
# La base reste OUVERTE et utilisée pendant la copie. Les fichiers copiés
# sont donc incohérents ; c'est le mode BACKUP qui rend la copie réparable :
#   ALTER DATABASE BEGIN BACKUP (dans la PDB) gèle l'en-tête des fichiers et
#   journalise des blocs complets ; à la restauration, les archives
#   produites depuis BEGIN BACKUP remettent les fichiers en cohérence.
#
# Étapes : 1. photographie de référence
#          2. BEGIN BACKUP sur AGENCE_PDB (V$BACKUP passe à ACTIVE)
#          3. copie compressée des fichiers de données de la PDB
#          4. END BACKUP
#          5. ARCHIVE LOG CURRENT : archive le redo qui couvre la copie
# Prérequis : base en ARCHIVELOG (20_passer_archivelog.sh)
# Usage     : ./scripts/shell/21_sauvegarde_chaud_manuelle.sh
# Résultat  : backups/chaud/manuel/{agence_pdb.tar.gz, liste_fichiers.txt, ...}
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

DEST_CT="$BACKUPS_CT/chaud/manuel"
DEST_HOTE="$BACKUPS_HOST/chaud/manuel"
attendre_base
sysdba_sql "ARCHIVE LOG LIST" | grep -q "Archive Mode" || { echo "La base n'est pas en ARCHIVELOG"; exit 1; }
docker exec "$CONTAINER" bash -c "rm -rf $DEST_CT && mkdir -p $DEST_CT && chmod 777 $DEST_CT"

echo ">> 1. Photographie des données de AGENCE_PDB"
etat_donnees "$DEST_HOTE/etat_agence.txt" AGENCE_PDB AGENCE_APP

echo ">> 2. Liste des fichiers de AGENCE_PDB et passage en mode BACKUP"
docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba \
  @"$SCRIPTS_CT/sql/90_verif/01_lister_fichiers.sql" AGENCE_PDB | grep '^/' > "$DEST_HOTE/liste_fichiers.txt"
cat "$DEST_HOTE/liste_fichiers.txt"
sysdba_sql "ALTER SESSION SET CONTAINER = AGENCE_PDB;
ALTER DATABASE BEGIN BACKUP;
SET HEADING OFF FEEDBACK OFF
SELECT '   fichier ' || file# || ' : ' || status FROM v\$backup;"

echo ">> 3. Copie des fichiers PENDANT que la base est ouverte"
debut=$(date +%s)
docker exec "$CONTAINER" tar -czPf "$DEST_CT/agence_pdb.tar.gz" -T "$DEST_CT/liste_fichiers.txt"
echo "   terminé en $(( $(date +%s) - debut )) s, taille : $(docker exec "$CONTAINER" du -h "$DEST_CT/agence_pdb.tar.gz" | cut -f1)"

echo ">> 4. Fin du mode BACKUP"
sysdba_sql "ALTER SESSION SET CONTAINER = AGENCE_PDB;
ALTER DATABASE END BACKUP;"

echo ">> 5. Archivage du journal courant (le redo de la période de copie doit être archivé)"
sysdba_sql "ALTER SYSTEM ARCHIVE LOG CURRENT;"
date '+%Y-%m-%d %H:%M:%S' > "$DEST_HOTE/date_sauvegarde.txt"
echo ">> Sauvegarde à chaud manuelle terminée : $DEST_HOTE"
