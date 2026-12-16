-- =============================================================================
-- 02_schema_agence.sql : le schéma AGENCE_APP (5 tables) dans AGENCE_PDB.
--
--   DESTINATIONS       pays / villes proposés
--   CLIENTS            clients de l'agence
--   VOYAGES            offres : destination, dates, prix, capacité, places restantes
--   RESERVATIONS       un client réserve N places sur un voyage
--   RESERVATIONS_AUDIT journal rempli automatiquement par un trigger (script 06)
--
--   DESTINATIONS 1──n VOYAGES 1──n RESERVATIONS n──1 CLIENTS
--
-- Lancer   : sqlplus / as sysdba @/scripts/02_schema_agence.sql
-- Résultat : 5 tables vides.
-- Relançable, mais SUPPRIME tout le schéma (tables, données, package, triggers) :
-- relancer ensuite les scripts 03 à 06 dans l'ordre.
-- =============================================================================
ALTER SESSION SET CONTAINER = agence_pdb;

-- Propriétaire du schéma. NO AUTHENTICATION = compte "schema only" : il possède
-- les tables mais PERSONNE ne peut s'y connecter. Les personnes utilisent leurs
-- propres comptes (admin / dev / lecteur, script 04), avec des droits limités.
-- (Au premier lancement, le DROP échoue avec ORA-01918 : normal.)
DROP USER agence_app CASCADE;
CREATE USER agence_app NO AUTHENTICATION
  DEFAULT TABLESPACE ts_agence QUOTA UNLIMITED ON ts_agence;

-- Les procédures et triggers s'exécutent avec les droits de leur propriétaire :
-- il lui faut ces privilèges directement (un rôle ne compterait pas).
GRANT CREATE TABLE, CREATE PROCEDURE, CREATE TRIGGER, CREATE JOB TO agence_app;

-- Le DBA crée les objets DANS le schéma AGENCE_APP sans s'y connecter.
ALTER SESSION SET CURRENT_SCHEMA = agence_app;

-- Ici, une erreur doit arrêter le script (au lieu de continuer en silence).
WHENEVER SQLERROR EXIT SQL.SQLCODE

CREATE TABLE destinations (
  id_destination NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,   -- numéro auto (1, 2, 3...)
  pays           VARCHAR2(60) NOT NULL,
  ville          VARCHAR2(60) NOT NULL,
  continent      VARCHAR2(20) NOT NULL
    CHECK (continent IN ('Afrique', 'Europe', 'Asie', 'Amérique', 'Océanie'))
);

CREATE TABLE clients (
  id_client        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom              VARCHAR2(50)  NOT NULL,
  prenom           VARCHAR2(50)  NOT NULL,
  email            VARCHAR2(120) NOT NULL UNIQUE,
  ville            VARCHAR2(60),
  date_inscription DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE voyages (
  id_voyage        NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_destination   NUMBER NOT NULL REFERENCES destinations,   -- clé étrangère
  date_depart      DATE   NOT NULL,
  date_retour      DATE   NOT NULL,
  prix             NUMBER(8,2) NOT NULL CHECK (prix > 0),      -- prix par personne
  capacite         NUMBER(3)   NOT NULL CHECK (capacite > 0),
  places_restantes NUMBER(3)   NOT NULL,
  CHECK (date_retour > date_depart),
  CHECK (places_restantes BETWEEN 0 AND capacite)              -- jamais de surréservation
);

CREATE TABLE reservations (
  id_reservation   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_client        NUMBER NOT NULL REFERENCES clients,
  id_voyage        NUMBER NOT NULL REFERENCES voyages,
  date_reservation DATE DEFAULT SYSDATE NOT NULL,
  nb_places        NUMBER(2)    NOT NULL CHECK (nb_places BETWEEN 1 AND 10),
  montant          NUMBER(10,2) NOT NULL CHECK (montant >= 0),
  statut           VARCHAR2(10) DEFAULT 'EN_ATTENTE' NOT NULL
    CHECK (statut IN ('CONFIRMEE', 'EN_ATTENTE', 'ANNULEE'))
);
-- Index sur les clés étrangères (jointures plus rapides)
CREATE INDEX ix_resa_client ON reservations (id_client);
CREATE INDEX ix_resa_voyage ON reservations (id_voyage);

-- Pas de clé étrangère ici : l'historique doit survivre à la réservation.
CREATE TABLE reservations_audit (
  id_audit       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_reservation NUMBER       NOT NULL,
  operation      VARCHAR2(6)  NOT NULL,          -- INSERT / UPDATE / DELETE
  ancien_statut  VARCHAR2(10),
  nouveau_statut VARCHAR2(10),
  utilisateur    VARCHAR2(128) NOT NULL,         -- qui a fait la modification
  date_operation TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

PROMPT Schéma AGENCE_APP créé : 5 tables.
EXIT
