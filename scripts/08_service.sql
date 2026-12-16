-- =============================================================================
-- 08_service.sql : le service Comptabilité dans SERVICE_PDB.
--
-- Rôle dans le sujet 6 : cette PDB doit CONTINUER À TRAVAILLER pendant que
-- AGENCE_PDB est en panne. Le script 09 y fait une opération par seconde ;
-- le script 10 vérifie ensuite qu'il n'y a pas eu de trou.
--
--   COMPTA      compte du service (propriétaire de la table)
--   OPERATIONS  une ligne par passage de la boucle du script 09
--
-- Lancer   : sqlplus / as sysdba @/scripts/08_service.sql
-- Relançable : le compte est supprimé puis recréé (ORA-01918 au 1er lancement : normal).
-- Mot de passe de DÉMONSTRATION.
-- =============================================================================
ALTER SESSION SET CONTAINER = service_pdb;

DROP USER compta CASCADE;
WHENEVER SQLERROR EXIT SQL.SQLCODE

CREATE USER compta IDENTIFIED BY "Compta_2026"
  DEFAULT TABLESPACE ts_service QUOTA UNLIMITED ON ts_service;
GRANT CREATE SESSION, CREATE TABLE TO compta;

CREATE TABLE compta.operations (
  id_operation NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  lancement    NUMBER NOT NULL,                   -- numéro du lancement du script 09
  horodatage   DATE   DEFAULT SYSDATE NOT NULL,   -- quand l'opération a été faite
  montant      NUMBER(8,2) NOT NULL
);

PROMPT Service Comptabilité prêt : compte COMPTA, table OPERATIONS.
EXIT
