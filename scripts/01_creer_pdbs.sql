-- =============================================================================
-- 01_creer_pdbs.sql : crée les deux PDB du projet.
--
--   AGENCE_PDB  : l'agence de voyages (clients, voyages, réservations).
--                 C'est la PDB dont on perdra les fichiers.
--   SERVICE_PDB : le service Comptabilité, qui doit rester ouvert pendant la panne.
--
-- Lancer   : sqlplus / as sysdba @/scripts/01_creer_pdbs.sql
-- Résultat : AGENCE_PDB et SERVICE_PDB en READ WRITE, chacune avec son
--            tablespace applicatif (TS_AGENCE, TS_SERVICE).
-- Une seule fois, sur une base neuve.
-- =============================================================================

-- 1. XEPDB1 est créée par l'image mais ne sert pas : on la supprime pour gagner
--    ~650 Mo de disque et alléger les sauvegardes (décision 0005).
--    (Erreur ORA-65011 si elle est déjà supprimée : sans gravité.)
ALTER PLUGGABLE DATABASE xepdb1 CLOSE IMMEDIATE;
DROP PLUGGABLE DATABASE xepdb1 INCLUDING DATAFILES;

-- 2. Création des PDB à partir du modèle PDB$SEED.
--    FILE_NAME_CONVERT met les fichiers de chaque PDB dans SON dossier :
--    /opt/oracle/oradata/XE/AGENCE_PDB/ et /opt/oracle/oradata/XE/SERVICE_PDB/.
--    C'est ce qui permettra de "perdre" uniquement les fichiers de AGENCE_PDB.
CREATE PLUGGABLE DATABASE agence_pdb
  ADMIN USER agence_pdbadmin IDENTIFIED BY "PdbAdmin_2026"
  FILE_NAME_CONVERT = ('/opt/oracle/oradata/XE/pdbseed/', '/opt/oracle/oradata/XE/AGENCE_PDB/');

CREATE PLUGGABLE DATABASE service_pdb
  ADMIN USER service_pdbadmin IDENTIFIED BY "PdbAdmin_2026"
  FILE_NAME_CONVERT = ('/opt/oracle/oradata/XE/pdbseed/', '/opt/oracle/oradata/XE/SERVICE_PDB/');

-- 3. Une PDB neuve est MOUNTED : on l'ouvre, puis SAVE STATE pour qu'elle se
--    rouvre toute seule au prochain démarrage de la CDB.
ALTER PLUGGABLE DATABASE agence_pdb OPEN;
ALTER PLUGGABLE DATABASE service_pdb OPEN;
ALTER PLUGGABLE DATABASE agence_pdb SAVE STATE;
ALTER PLUGGABLE DATABASE service_pdb SAVE STATE;

-- 4. Un tablespace applicatif par PDB (un tablespace = un ou plusieurs fichiers .dbf).
--    AUTOEXTEND plafonné : le disque est limité.
ALTER SESSION SET CONTAINER = agence_pdb;
CREATE TABLESPACE ts_agence
  DATAFILE '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
  SIZE 100M AUTOEXTEND ON NEXT 20M MAXSIZE 1G;
ALTER DATABASE DEFAULT TABLESPACE ts_agence;

ALTER SESSION SET CONTAINER = service_pdb;
CREATE TABLESPACE ts_service
  DATAFILE '/opt/oracle/oradata/XE/SERVICE_PDB/ts_service01.dbf'
  SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;
ALTER DATABASE DEFAULT TABLESPACE ts_service;

-- 5. Vérification : l'architecture obtenue
ALTER SESSION SET CONTAINER = CDB$ROOT;
SET LINESIZE 150 PAGESIZE 100
COLUMN pdb       FORMAT A12
COLUMN tablespace FORMAT A12
COLUMN fichier   FORMAT A60

PROMPT === Mode d'archivage et conteneurs ===
SELECT name, log_mode, open_mode FROM v$database;
SELECT con_id, name AS pdb, open_mode FROM v$pdbs ORDER BY con_id;

PROMPT === Fichiers de données, par conteneur ===
SELECT c.name AS pdb, t.name AS tablespace, d.name AS fichier, ROUND(d.bytes/1024/1024) AS mo
FROM   v$datafile d
JOIN   v$tablespace t ON t.ts# = d.ts# AND t.con_id = d.con_id
JOIN   v$containers c ON c.con_id = d.con_id
ORDER  BY d.con_id, d.file#;

PROMPT === Fichiers de contrôle et redo logs (communs à toute la CDB) ===
SELECT name AS fichier FROM v$controlfile;
SELECT group#, member AS fichier FROM v$logfile ORDER BY group#;

EXIT
