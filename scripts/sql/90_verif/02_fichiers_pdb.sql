-- =============================================================================
-- 02_fichiers_pdb.sql : numéros des fichiers de données d'une PDB, séparés par
-- des virgules (pour RECOVER DATAFILE dans SQL*Plus).
-- Usage : sqlplus / as sysdba @02_fichiers_pdb.sql <NOM_PDB>
-- =============================================================================
SET FEEDBACK OFF HEADING OFF PAGESIZE 0 VERIFY OFF
SELECT LISTAGG(d.file#, ',') WITHIN GROUP (ORDER BY d.file#)
FROM   v$datafile d JOIN v$pdbs p ON p.con_id = d.con_id
WHERE  p.name = UPPER('&1');
EXIT
