-- =============================================================================
-- 00_creer_proprietaire.sql : crée le propriétaire du schéma applicatif AGENCE_APP.
--
-- AGENCE_APP possède les tables, séquences, procédures et triggers de l'agence.
-- C'est un compte "schema only" (NO AUTHENTICATION, Oracle 18c+) : personne ne
-- peut s'y connecter directement. Les objets sont créés par le DBA et utilisés
-- par les comptes nominatifs (admin / dev / lecteur) créés en phase 2
-- (décision 0008).
--
-- Prérequis : AGENCE_PDB ouverte, tablespace TS_AGENCE créé (phase 0).
-- Usage     : sqlplus / as sysdba @00_creer_proprietaire.sql
-- Résultat  : utilisateur AGENCE_APP présent, quota illimité sur TS_AGENCE.
-- Ré-exécutable : l'utilisateur existant est conservé.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_users WHERE username = 'AGENCE_APP';
  IF v_nb = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER agence_app NO AUTHENTICATION
                       DEFAULT TABLESPACE ts_agence
                       QUOTA UNLIMITED ON ts_agence';
    DBMS_OUTPUT.PUT_LINE('Utilisateur AGENCE_APP créé.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Utilisateur AGENCE_APP déjà présent.');
  END IF;
END;
/

-- Privilèges nécessaires aux objets qu'il possède (procédures et triggers
-- s'exécutent avec les droits de leur propriétaire : ils ont besoin de
-- privilèges accordés directement, pas via un rôle).
GRANT CREATE TABLE, CREATE SEQUENCE, CREATE VIEW,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE JOB TO agence_app;

EXIT
