-- =============================================================================
-- 11_creer_roles.sql : rôles applicatifs et leurs privilèges (phase 2).
--
-- Les privilèges sont donnés aux RÔLES, jamais directement aux personnes :
-- changer les droits d'un profil = modifier un seul rôle.
--
--   ROLE_AGENCE_LECTURE  connexion + SELECT sur toutes les tables de AGENCE_APP
--   ROLE_AGENCE_DEV      LECTURE + INSERT/UPDATE/DELETE sur les tables métier
--                        + création d'objets dans son propre schéma
--   ROLE_AGENCE_ADMIN    DEV + gestion des utilisateurs/rôles/profils de la PDB
--                        + lecture du dictionnaire (V$DATAFILE, DBA_USERS...)
--
-- Prérequis : tables de AGENCE_APP créées (phase 1).
-- Usage     : sqlplus / as sysdba @11_creer_roles.sql
-- Résultat  : 3 rôles avec leurs privilèges. Ré-exécutable (les GRANT sont
--             idempotents ; relancer après l'ajout de nouvelles tables).
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
SET SERVEROUTPUT ON SIZE UNLIMITED  -- à réactiver après un changement de conteneur

-- Création des rôles manquants
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(30);
  v_roles t_liste := t_liste('ROLE_AGENCE_LECTURE', 'ROLE_AGENCE_DEV', 'ROLE_AGENCE_ADMIN');
  v_nb NUMBER;
BEGIN
  FOR i IN 1 .. v_roles.COUNT LOOP
    SELECT COUNT(*) INTO v_nb FROM dba_roles WHERE role = v_roles(i);
    IF v_nb = 0 THEN
      EXECUTE IMMEDIATE 'CREATE ROLE ' || v_roles(i);
      DBMS_OUTPUT.PUT_LINE('Rôle ' || v_roles(i) || ' créé.');
    END IF;
  END LOOP;
END;
/

-- ---------------------------------------------------------------- LECTURE
GRANT CREATE SESSION TO role_agence_lecture;

-- ---------------------------------------------------------------- DEV
-- Le rôle DEV hérite de tout le rôle LECTURE
GRANT role_agence_lecture TO role_agence_dev;
GRANT CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE PROCEDURE,
      CREATE TRIGGER, CREATE SYNONYM, CREATE TYPE TO role_agence_dev;

-- ---------------------------------------------------------------- ADMIN
GRANT role_agence_dev TO role_agence_admin;
GRANT CREATE USER, ALTER USER, DROP USER,
      CREATE ROLE, CREATE PROFILE, ALTER PROFILE,
      SELECT ANY DICTIONARY,          -- V$DATAFILE, V$PDBS, DBA_USERS... (suivi, sauvegardes)
      ALTER SESSION,
      CREATE ANY VIEW TO role_agence_admin;

-- ---------------------------------------------------------------- Privilèges objet
-- Boucle sur les tables de AGENCE_APP : toute nouvelle table est prise en
-- compte en relançant ce script.
DECLARE
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = 'AGENCE_APP' ORDER BY table_name) LOOP
    -- Lecture pour tout le monde
    EXECUTE IMMEDIATE 'GRANT SELECT ON agence_app.' || t.table_name || ' TO role_agence_lecture';
    -- Écriture pour les développeurs, sauf le journal d'audit (rempli uniquement par trigger)
    IF t.table_name <> 'RESERVATIONS_AUDIT' THEN
      EXECUTE IMMEDIATE 'GRANT INSERT, UPDATE, DELETE ON agence_app.' || t.table_name || ' TO role_agence_dev';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Droits accordés sur AGENCE_APP.' || t.table_name);
  END LOOP;
END;
/

EXIT
