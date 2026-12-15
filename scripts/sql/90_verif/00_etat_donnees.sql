-- =============================================================================
-- 00_etat_donnees.sql : "photographie" des données d'un schéma, pour comparer
-- avant / après une restauration.
--
-- Pour chaque table du schéma : nombre de lignes et empreinte = somme des
-- ORA_HASH de toutes les colonnes de chaque ligne. Deux photographies
-- identiques => mêmes données, ligne pour ligne.
--
-- Usage    : sqlplus / as sysdba @00_etat_donnees.sql <PDB> <PROPRIETAIRE>
-- Résultat : lignes "PROPRIETAIRE.TABLE|nb_lignes|empreinte", triées.
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF HEADING OFF VERIFY OFF LINESIZE 200
WHENEVER SQLERROR EXIT SQL.SQLCODE
ALTER SESSION SET CONTAINER = &1;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
-- Format de date fixe : l'empreinte ne doit pas dépendre des paramètres NLS
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD HH24:MI:SS';
ALTER SESSION SET NLS_TIMESTAMP_FORMAT = 'YYYY-MM-DD HH24:MI:SS.FF';
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

DECLARE
  v_expr  VARCHAR2(32767);
  v_nb    NUMBER;
  v_hash  NUMBER;
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = UPPER('&2') ORDER BY table_name) LOOP
    v_expr := NULL;
    FOR c IN (SELECT column_name FROM dba_tab_columns
              WHERE owner = UPPER('&2') AND table_name = t.table_name ORDER BY column_id) LOOP
      v_expr := v_expr || CASE WHEN v_expr IS NOT NULL THEN q'[ || '|' || ]' END || '"' || c.column_name || '"';
    END LOOP;
    EXECUTE IMMEDIATE 'SELECT COUNT(*), NVL(SUM(ORA_HASH(' || v_expr || ')), 0) FROM '
                      || UPPER('&2') || '."' || t.table_name || '"'
      INTO v_nb, v_hash;
    DBMS_OUTPUT.PUT_LINE(UPPER('&2') || '.' || t.table_name || '|' || v_nb || '|' || v_hash);
  END LOOP;
END;
/
EXIT
