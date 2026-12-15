-- =============================================================================
-- 01_creer_tables.sql : tables du schéma AGENCE_APP (agence de voyages).
--
--   DESTINATIONS       pays / villes proposés
--   CLIENTS            clients de l'agence
--   VOYAGES            offres de voyage (destination, dates, prix, places)
--   RESERVATIONS       un client réserve N places sur un voyage
--   PAIEMENTS          paiements liés aux réservations
--   RESERVATIONS_AUDIT journal rempli par trigger (phase 3)
--
-- Modèle :  DESTINATIONS 1──n VOYAGES 1──n RESERVATIONS n──1 CLIENTS
--                                         RESERVATIONS 1──n PAIEMENTS
--
-- Prérequis : 00_creer_proprietaire.sql exécuté.
-- Usage     : sqlplus / as sysdba @01_creer_tables.sql
-- Résultat  : 6 tables vides avec clés, contraintes, index et commentaires.
-- ATTENTION : ré-exécutable, mais SUPPRIME les tables existantes et leurs données.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
-- Les objets sont créés dans le schéma AGENCE_APP sans s'y connecter
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

-- Suppression des tables existantes (ordre inverse des clés étrangères)
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables
            WHERE owner = 'AGENCE_APP'
              AND table_name IN ('RESERVATIONS_AUDIT','PAIEMENTS','RESERVATIONS',
                                 'VOYAGES','CLIENTS','DESTINATIONS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE agence_app.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    DBMS_OUTPUT.PUT_LINE('Table ' || t.table_name || ' supprimée.');
  END LOOP;
END;
/

-- -----------------------------------------------------------------------------
CREATE TABLE destinations (
  id_destination NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_destinations PRIMARY KEY,
  pays           VARCHAR2(60)  NOT NULL,
  ville          VARCHAR2(60)  NOT NULL,
  continent      VARCHAR2(20)  NOT NULL
    CONSTRAINT ck_dest_continent CHECK (continent IN ('Afrique','Europe','Asie','Amérique','Océanie')),
  CONSTRAINT uq_dest_pays_ville UNIQUE (pays, ville)
);
COMMENT ON TABLE destinations IS 'Destinations (pays / ville) proposées par l''agence';

-- -----------------------------------------------------------------------------
CREATE TABLE clients (
  id_client        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_clients PRIMARY KEY,
  nom              VARCHAR2(50)  NOT NULL,
  prenom           VARCHAR2(50)  NOT NULL,
  email            VARCHAR2(120) NOT NULL CONSTRAINT uq_clients_email UNIQUE
    CONSTRAINT ck_clients_email CHECK (email LIKE '%_@_%._%'),
  telephone        VARCHAR2(20),
  ville            VARCHAR2(60),
  date_naissance   DATE,
  date_inscription DATE DEFAULT SYSDATE NOT NULL
);
COMMENT ON TABLE clients IS 'Clients de l''agence de voyages';

-- -----------------------------------------------------------------------------
CREATE TABLE voyages (
  id_voyage        NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_voyages PRIMARY KEY,
  id_destination   NUMBER NOT NULL
    CONSTRAINT fk_voyages_destination REFERENCES destinations (id_destination),
  libelle          VARCHAR2(120) NOT NULL,
  date_depart      DATE NOT NULL,
  date_retour      DATE NOT NULL,
  prix_unitaire    NUMBER(10,2) NOT NULL CONSTRAINT ck_voyages_prix CHECK (prix_unitaire > 0),
  capacite         NUMBER(4)    NOT NULL CONSTRAINT ck_voyages_capacite CHECK (capacite > 0),
  places_restantes NUMBER(4)    NOT NULL,
  CONSTRAINT ck_voyages_dates  CHECK (date_retour > date_depart),
  CONSTRAINT ck_voyages_places CHECK (places_restantes BETWEEN 0 AND capacite)
);
COMMENT ON TABLE voyages IS 'Offres de voyage : destination, dates, prix par personne, places';
CREATE INDEX ix_voyages_destination ON voyages (id_destination);

-- -----------------------------------------------------------------------------
CREATE TABLE reservations (
  id_reservation   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_reservations PRIMARY KEY,
  id_client        NUMBER NOT NULL CONSTRAINT fk_resa_client REFERENCES clients (id_client),
  id_voyage        NUMBER NOT NULL CONSTRAINT fk_resa_voyage REFERENCES voyages (id_voyage),
  date_reservation DATE   DEFAULT SYSDATE NOT NULL,
  nb_places        NUMBER(2) NOT NULL CONSTRAINT ck_resa_places CHECK (nb_places BETWEEN 1 AND 10),
  montant_total    NUMBER(12,2) NOT NULL CONSTRAINT ck_resa_montant CHECK (montant_total >= 0),
  statut           VARCHAR2(12) DEFAULT 'EN_ATTENTE' NOT NULL
    CONSTRAINT ck_resa_statut CHECK (statut IN ('CONFIRMEE','EN_ATTENTE','ANNULEE'))
);
COMMENT ON TABLE reservations IS 'Réservations : un client réserve nb_places sur un voyage';
CREATE INDEX ix_resa_client ON reservations (id_client);
CREATE INDEX ix_resa_voyage ON reservations (id_voyage);

-- -----------------------------------------------------------------------------
CREATE TABLE paiements (
  id_paiement    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_paiements PRIMARY KEY,
  id_reservation NUMBER NOT NULL CONSTRAINT fk_paiements_resa REFERENCES reservations (id_reservation),
  date_paiement  DATE   DEFAULT SYSDATE NOT NULL,
  montant        NUMBER(12,2) NOT NULL CONSTRAINT ck_paiements_montant CHECK (montant > 0),
  mode_paiement  VARCHAR2(10) NOT NULL
    CONSTRAINT ck_paiements_mode CHECK (mode_paiement IN ('CARTE','VIREMENT','ESPECES','CHEQUE'))
);
COMMENT ON TABLE paiements IS 'Paiements (éventuellement en plusieurs fois) des réservations';
CREATE INDEX ix_paiements_resa ON paiements (id_reservation);

-- -----------------------------------------------------------------------------
-- Pas de clé étrangère : l'historique doit survivre à la suppression d'une réservation.
CREATE TABLE reservations_audit (
  id_audit       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_resa_audit PRIMARY KEY,
  id_reservation NUMBER       NOT NULL,
  operation      VARCHAR2(6)  NOT NULL CONSTRAINT ck_audit_op CHECK (operation IN ('INSERT','UPDATE','DELETE')),
  ancien_statut  VARCHAR2(12),
  nouveau_statut VARCHAR2(12),
  utilisateur    VARCHAR2(128) DEFAULT USER NOT NULL,
  date_operation TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);
COMMENT ON TABLE reservations_audit IS 'Journal des modifications de RESERVATIONS (rempli par trigger)';

PROMPT Tables AGENCE_APP créées.
EXIT
