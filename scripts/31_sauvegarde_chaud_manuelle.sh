#!/bin/bash
# =============================================================================
# 31_sauvegarde_chaud_manuelle.sh : sauvegarde À CHAUD manuelle de AGENCE_PDB.
#
# À CHAUD = la base reste OUVERTE et utilisée pendant la copie. Les fichiers
# copiés sont donc incohérents (certains blocs changent pendant la lecture).
# C'est le mode BACKUP qui rend cette copie utilisable :
#   BEGIN BACKUP : Oracle fige le SCN de départ dans l'en-tête des fichiers et
#                  écrit des blocs complets dans le redo ;
#   à la restauration, les archives produites depuis BEGIN BACKUP remettent
#   les fichiers en cohérence.
# Exécuté DANS la PDB, BEGIN BACKUP ne concerne que les fichiers de cette PDB.
#
# Prérequis : base en ARCHIVELOG (script 30).
# Lancer    : docker exec -it oracle-agence /scripts/31_sauvegarde_chaud_manuelle.sh
# Résultat  : /backups/chaud_manuelle/agence_pdb.tar.gz (~80 Mo)
# =============================================================================
set -u
DEST=/backups/chaud_manuelle
mkdir -p "$DEST"

echo ">> 1. AGENCE_PDB en mode BACKUP (la base reste ouverte)"
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = agence_pdb;
ALTER DATABASE BEGIN BACKUP;
SELECT file#, status FROM v$backup;
EOF

echo ">> 2. Copie des fichiers de AGENCE_PDB PENDANT que la base travaille"
cd /
# tar peut signaler "file changed as we read it" : c'est normal à chaud, et
# c'est justement ce que le mode BACKUP + les archives vont corriger.
tar czf "$DEST/agence_pdb.tar.gz" opt/oracle/oradata/XE/AGENCE_PDB
ls -lh "$DEST"

echo ">> 3. Fin du mode BACKUP, puis archivage du redo courant"
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = agence_pdb;
ALTER DATABASE END BACKUP;
-- Retour à la racine : l'archivage concerne toute la CDB.
-- Le redo qui couvre la copie doit être dans une ARCHIVE pour la restauration.
ALTER SESSION SET CONTAINER = CDB$ROOT;
ALTER SYSTEM ARCHIVE LOG CURRENT;
EOF
echo ">> Sauvegarde à chaud manuelle terminée."
