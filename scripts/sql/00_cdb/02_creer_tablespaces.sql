-- =============================================================================
-- 02_creer_tablespaces.sql : un tablespace applicatif par PDB.
--
--   AGENCE_PDB  -> TS_AGENCE  (schéma AGENCE_APP, utilisateurs admin/dev/lecteur)
--   SERVICE_PDB -> TS_SERVICE (schéma SERVICE_APP, charge continue)
--
-- Usage    : sqlplus / as sysdba @02_creer_tablespaces.sql
-- Résultat : tablespaces créés (ou ignorés s'ils existent) et définis comme
--            tablespace par défaut de chaque PDB.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- Bloc réutilisé pour chaque PDB : crée le tablespace s'il n'existe pas.
-- Taille initiale modeste + AUTOEXTEND plafonné : l'espace disque est limité.
ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_tablespaces WHERE tablespace_name = 'TS_AGENCE';
  IF v_nb = 0 THEN
    EXECUTE IMMEDIATE q'[CREATE TABLESPACE ts_agence
      DATAFILE '/opt/oracle/oradata/XE/AGENCE_PDB/ts_agence01.dbf'
      SIZE 100M AUTOEXTEND ON NEXT 20M MAXSIZE 1G]';
    DBMS_OUTPUT.PUT_LINE('TS_AGENCE créé.');
  END IF;
  EXECUTE IMMEDIATE 'ALTER DATABASE DEFAULT TABLESPACE ts_agence';
END;
/

ALTER SESSION SET CONTAINER = SERVICE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_tablespaces WHERE tablespace_name = 'TS_SERVICE';
  IF v_nb = 0 THEN
    EXECUTE IMMEDIATE q'[CREATE TABLESPACE ts_service
      DATAFILE '/opt/oracle/oradata/XE/SERVICE_PDB/ts_service01.dbf'
      SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M]';
    DBMS_OUTPUT.PUT_LINE('TS_SERVICE créé.');
  END IF;
  EXECUTE IMMEDIATE 'ALTER DATABASE DEFAULT TABLESPACE ts_service';
END;
/

EXIT
