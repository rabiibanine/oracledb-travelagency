-- =============================================================================
-- 01_lister_fichiers.sql : liste des fichiers physiques à copier pour une
-- sauvegarde manuelle (un chemin par ligne).
--
--   TOUT       : tous les fichiers de données (racine, PDB$SEED, toutes les PDB),
--                fichiers de contrôle, redo logs, SPFILE et fichier de mots de passe
--                -> sauvegarde à froid complète de la CDB
--   <NOM_PDB>  : fichiers de données de cette PDB uniquement
--                -> sauvegarde à chaud de la PDB
--
-- Les fichiers temporaires (TEMP) ne sont pas sauvegardés : Oracle les recrée.
-- Usage : sqlplus / as sysdba @01_lister_fichiers.sql TOUT|<NOM_PDB>
-- =============================================================================
SET FEEDBACK OFF HEADING OFF PAGESIZE 0 LINESIZE 300 TRIMSPOOL ON VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

SELECT d.name FROM v$datafile d
WHERE  '&1' = 'TOUT' OR d.con_id = (SELECT con_id FROM v$pdbs WHERE name = UPPER('&1'))
UNION ALL SELECT name   FROM v$controlfile WHERE '&1' = 'TOUT'
UNION ALL SELECT member FROM v$logfile     WHERE '&1' = 'TOUT'
-- SPFILE et fichier de mots de passe : dans l'image gvenzl, $ORACLE_HOME/dbs
-- contient des liens symboliques vers oradata/dbconfig ; on copie les vrais fichiers.
UNION ALL SELECT '/opt/oracle/oradata/dbconfig/XE/spfileXE.ora' FROM dual WHERE '&1' = 'TOUT'
UNION ALL SELECT '/opt/oracle/oradata/dbconfig/XE/orapwXE'      FROM dual WHERE '&1' = 'TOUT';
EXIT
