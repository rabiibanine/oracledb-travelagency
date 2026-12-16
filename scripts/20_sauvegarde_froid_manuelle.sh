#!/bin/bash
# =============================================================================
# 20_sauvegarde_froid_manuelle.sh : sauvegarde À FROID manuelle de toute la CDB.
#
# À FROID = base ARRÊTÉE proprement. Tous les fichiers sont alors cohérents
# (même SCN), il suffit de les copier. On copie TOUT :
#   /opt/oracle/oradata/XE        fichiers de données (racine, seed, 2 PDB),
#                                 fichiers de contrôle, redo logs
#   /opt/oracle/oradata/dbconfig  SPFILE (paramètres) et fichier de mots de passe
# En NOARCHIVELOG, c'est la seule sauvegarde manuelle possible.
#
# Lancer   : docker exec -it oracle-agence /scripts/20_sauvegarde_froid_manuelle.sh
# Résultat : /backups/froid_manuelle/cdb.tar.gz (~500 Mo compressé), base rouverte.
# Avant    : sqlplus / as sysdba @/scripts/11_verifier.sql  (noter l'état sauvegardé)
# =============================================================================
set -euo pipefail
DEST=/backups/froid_manuelle
mkdir -p "$DEST"

echo ">> 1. Arrêt propre de la base"
sqlplus -s / as sysdba <<'EOF'
SHUTDOWN IMMEDIATE
EOF

echo ">> 2. Copie compressée de tous les fichiers (base arrêtée)"
cd /                                      # chemins relatifs dans l'archive : opt/oracle/...
time tar czf "$DEST/cdb.tar.gz" opt/oracle/oradata/XE opt/oracle/oradata/dbconfig
ls -lh "$DEST"

echo ">> 3. Redémarrage"
sqlplus -s / as sysdba <<'EOF'
STARTUP
EOF
echo ">> Sauvegarde à froid manuelle terminée."
