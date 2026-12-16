#!/bin/bash
# =============================================================================
# 33_panne_agence.sh : LA PANNE DU SUJET 6. Les fichiers de AGENCE_PDB sont
# perdus alors que la base est ouverte et que SERVICE_PDB travaille.
#
#   1. activité APRÈS la sauvegarde : deux clients MARQUEUR
#        - le 1er, suivi d'un ARCHIVE LOG CURRENT, finit dans une ARCHIVE
#        - le 2e reste dans le redo EN LIGNE (pas encore archivé)
#      Une restauration complète doit retrouver les deux.
#   2. photo de l'état juste avant la panne (script 11)
#   3. PANNE : suppression des fichiers de données de AGENCE_PDB
#   4. Linux laisse lire un fichier supprimé tant qu'il est ouvert : Oracle ne
#      voit rien. On ferme donc la PDB brutalement (CLOSE ABORT, comme un crash)
#      et sa réouverture échoue : ORA-01157 / ORA-01110.
#
# Avant     : une sauvegarde à chaud (31 et/ou 32), et le script 09 qui tourne
#             dans un deuxième terminal.
# Lancer    : docker exec -it oracle-agence /scripts/33_panne_agence.sh
# Ensuite   : 34 (manuel) ou 35 (RMAN).
# =============================================================================
set -u

echo ">> 1. Activité après la sauvegarde"
sqlplus -s / as sysdba <<'EOF'
ALTER SESSION SET CONTAINER = agence_pdb;
INSERT INTO agence_app.clients (nom, prenom, email)
VALUES ('MARQUEUR', TO_CHAR(SYSDATE, 'HH24:MI:SS'), 'marqueur' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF') || '@test.ma');
COMMIT;
-- Le redo du 1er marqueur part dans une archive
ALTER SESSION SET CONTAINER = CDB$ROOT;
ALTER SYSTEM ARCHIVE LOG CURRENT;
ALTER SESSION SET CONTAINER = agence_pdb;
EXEC DBMS_SESSION.SLEEP(1)
INSERT INTO agence_app.clients (nom, prenom, email)
VALUES ('MARQUEUR', TO_CHAR(SYSDATE, 'HH24:MI:SS'), 'marqueur' || TO_CHAR(SYSTIMESTAMP, 'HH24MISSFF') || '@test.ma');
COMMIT;
EOF

echo ">> 2. État juste avant la panne"
sqlplus -s / as sysdba @/scripts/11_verifier.sql

echo ">> 3. PANNE : suppression des fichiers de AGENCE_PDB (base ouverte)"
rm -v /opt/oracle/oradata/XE/AGENCE_PDB/*.dbf

echo ">> 4. Fermeture brutale de AGENCE_PDB et tentative de réouverture"
sqlplus -s / as sysdba <<'EOF'
ALTER PLUGGABLE DATABASE agence_pdb CLOSE ABORT;
ALTER PLUGGABLE DATABASE agence_pdb OPEN;
COLUMN name FORMAT A12
SELECT name, open_mode FROM v$pdbs;
SELECT file#, error FROM v$recover_file;
EOF
echo ">> AGENCE_PDB est hors service ; la racine et SERVICE_PDB restent ouvertes"
echo "   (regarder le terminal du script 09 : il continue)."
