-- =============================================================================
-- 00_supprimer_xepdb1.sql : supprime la PDB par défaut XEPDB1 (non utilisée).
--
-- Pourquoi : XEPDB1 est créée automatiquement par l'image XE mais ne sert pas
-- au projet. La supprimer libère ~650 Mo de disque (espace limité sur la
-- machine) et allège les sauvegardes complètes de la CDB (décision 0005).
-- Usage    : sqlplus / as sysdba @00_supprimer_xepdb1.sql
-- Résultat : XEPDB1 n'apparaît plus dans V$PDBS. Ré-exécutable.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM v$pdbs WHERE name = 'XEPDB1';
  IF v_nb = 0 THEN
    DBMS_OUTPUT.PUT_LINE('XEPDB1 absente : rien à faire.');
    RETURN;
  END IF;
  -- Une PDB doit être fermée avant d'être supprimée
  EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE XEPDB1 CLOSE IMMEDIATE';
  -- INCLUDING DATAFILES : supprime aussi ses fichiers du disque
  EXECUTE IMMEDIATE 'DROP PLUGGABLE DATABASE XEPDB1 INCLUDING DATAFILES';
  DBMS_OUTPUT.PUT_LINE('XEPDB1 supprimée.');
END;
/

EXIT
