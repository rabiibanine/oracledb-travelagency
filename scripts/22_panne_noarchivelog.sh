#!/bin/bash
# =============================================================================
# 22_panne_noarchivelog.sh : perte des fichiers de AGENCE_PDB, base en NOARCHIVELOG.
#
#   1. un client MARQUEUR est inséré APRÈS la sauvegarde
#   2. SHUTDOWN ABORT : arrêt brutal, comme une coupure de courant
#   3. PANNE : suppression des fichiers de données de AGENCE_PDB
#   4. STARTUP : après un arrêt brutal, Oracle doit faire une récupération
#      d'instance qui a besoin de TOUS les fichiers => la CDB reste MOUNTED,
#      ORA-01157. SERVICE_PDB est donc arrêtée elle aussi.
#
# Prérequis : une sauvegarde à froid (20 et/ou 21), base en NOARCHIVELOG.
# Lancer    : docker exec -it oracle-agence /scripts/22_panne_noarchivelog.sh
# Ensuite   : restaurer avec 23 (manuel) ou 24 (RMAN).
# =============================================================================
set -u

echo ">> 1. Modification APRÈS la sauvegarde : un client MARQUEUR"
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = agence_pdb;
INSERT INTO agence_app.clients (nom, prenom, email)
VALUES ('MARQUEUR', TO_CHAR(SYSDATE, 'HH24:MI:SS'), 'marqueur' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF') || '@test.ma');
COMMIT;
EOF

echo ">> 2. Arrêt brutal (SHUTDOWN ABORT)"
sqlplus -s / as sysdba <<'EOF'
SHUTDOWN ABORT
EOF

echo ">> 3. PANNE : suppression des fichiers de AGENCE_PDB"
rm -v /opt/oracle/oradata/XE/AGENCE_PDB/*.dbf

echo ">> 4. Redémarrage : attendu ORA-01157, base seulement MOUNTED"
sqlplus -s / as sysdba <<'EOF'
STARTUP
COLUMN name FORMAT A12
SELECT name, open_mode FROM v$database;
SELECT name, open_mode FROM v$pdbs;
SELECT file#, error FROM v$recover_file;
EOF
echo ">> Toute la CDB est hors service. En NOARCHIVELOG il faut restaurer TOUTE"
echo "   la base depuis la sauvegarde à froid : script 23 (manuel) ou 24 (RMAN)."
