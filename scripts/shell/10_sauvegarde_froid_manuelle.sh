#!/usr/bin/env bash
# =============================================================================
# 10_sauvegarde_froid_manuelle.sh : sauvegarde À FROID manuelle de toute la CDB.
#
# Principe : base arrêtée proprement (SHUTDOWN IMMEDIATE) => fichiers cohérents,
# il suffit de les copier. On copie TOUS les fichiers : données (racine, seed,
# les 2 PDB), contrôle, redo logs, SPFILE, fichier de mots de passe. En mode
# NOARCHIVELOG, c'est la seule sauvegarde manuelle possible.
#
# Étapes : 1. photographie des données (référence pour la vérification)
#          2. liste des fichiers depuis V$DATAFILE, V$CONTROLFILE, V$LOGFILE
#          3. SHUTDOWN IMMEDIATE
#          4. copie compressée (tar + gzip, l'espace disque est limité)
#          5. STARTUP
# Usage    : ./scripts/shell/10_sauvegarde_froid_manuelle.sh
# Résultat : backups/froid/manuel/{cdb.tar.gz, liste_fichiers.txt, etat_*.txt}
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

DEST_CT="$BACKUPS_CT/froid/manuel"
DEST_HOTE="$BACKUPS_HOST/froid/manuel"
attendre_base
# chmod 777 : le dossier est créé par l'utilisateur oracle du conteneur, mais
# les scripts shell de l'hôte y écrivent aussi (photographies, liste)
docker exec "$CONTAINER" bash -c "rm -rf $DEST_CT && mkdir -p $DEST_CT && chmod 777 $DEST_CT"

echo ">> 1. Photographie des données (référence)"
etat_donnees "$DEST_HOTE/etat_agence.txt"  AGENCE_PDB  AGENCE_APP
etat_donnees "$DEST_HOTE/etat_service.txt" SERVICE_PDB SERVICE_APP
cat "$DEST_HOTE/etat_agence.txt"

echo ">> 2. Liste des fichiers à sauvegarder"
docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba \
  @"$SCRIPTS_CT/sql/90_verif/01_lister_fichiers.sql" TOUT | grep '^/' > "$DEST_HOTE/liste_fichiers.txt"
cat "$DEST_HOTE/liste_fichiers.txt"

echo ">> 3. Arrêt propre de la base (SHUTDOWN IMMEDIATE)"
sysdba_sql "SHUTDOWN IMMEDIATE"

echo ">> 4. Copie compressée des fichiers ($(wc -l < "$DEST_HOTE/liste_fichiers.txt") fichiers)"
debut=$(date +%s)
# -P : chemins absolus conservés, pour restaurer chaque fichier à sa place
docker exec "$CONTAINER" tar -czPf "$DEST_CT/cdb.tar.gz" -T "$DEST_CT/liste_fichiers.txt"
echo "   terminé en $(( $(date +%s) - debut )) s, taille : $(docker exec "$CONTAINER" du -h "$DEST_CT/cdb.tar.gz" | cut -f1)"

echo ">> 5. Redémarrage (STARTUP)"
sysdba_sql "STARTUP"
attendre_base
date '+%Y-%m-%d %H:%M:%S' > "$DEST_HOTE/date_sauvegarde.txt"
echo ">> Sauvegarde à froid manuelle terminée : $DEST_HOTE"
