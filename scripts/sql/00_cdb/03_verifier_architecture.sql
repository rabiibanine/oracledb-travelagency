-- =============================================================================
-- 03_verifier_architecture.sql : photographie de l'architecture (pour le rapport).
--
-- Affiche : mode d'archivage, conteneurs et leur état, fichiers de données
-- par conteneur, fichiers de contrôle et groupes de redo log.
-- Usage   : sqlplus / as sysdba @03_verifier_architecture.sql
-- =============================================================================
SET LINESIZE 200 PAGESIZE 100
COLUMN name        FORMAT A60
COLUMN pdb         FORMAT A12
COLUMN open_mode   FORMAT A12
COLUMN tablespace  FORMAT A12
COLUMN member      FORMAT A50

PROMPT === Base et mode d'archivage ===
SELECT name, log_mode, open_mode FROM v$database;

PROMPT === Conteneurs (PDB) ===
SELECT con_id, name AS pdb, open_mode FROM v$pdbs ORDER BY con_id;

PROMPT === Fichiers de données par conteneur ===
SELECT c.name AS pdb, t.name AS tablespace, d.name, ROUND(d.bytes/1024/1024) AS mo
FROM   v$datafile d
JOIN   v$tablespace t ON t.ts# = d.ts# AND t.con_id = d.con_id
JOIN   v$containers c ON c.con_id = d.con_id
ORDER  BY d.con_id, d.file#;

PROMPT === Fichiers de contrôle ===
SELECT name FROM v$controlfile;

PROMPT === Redo logs ===
SELECT group#, member FROM v$logfile ORDER BY group#;

EXIT
