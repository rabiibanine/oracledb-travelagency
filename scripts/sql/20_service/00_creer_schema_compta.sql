-- =============================================================================
-- 00_creer_schema_compta.sql : schéma du service Comptabilité dans SERVICE_PDB.
--
-- Rôle dans le projet : cette PDB doit RESTER ACTIVE pendant la perte des
-- fichiers de AGENCE_PDB (sujet 6). Elle reçoit une charge continue
-- (scripts/shell/06_charge_continue.sh) qui écrit une ligne HEARTBEAT par
-- seconde ; l'absence de trou dans HEARTBEAT prouve la continuité de service.
--
--   SERVICE_APP   propriétaire du schéma (NO AUTHENTICATION, comme AGENCE_APP)
--   COMPTA_USER   compte applicatif utilisé par la charge continue
--   COMPTES       plan de comptes simplifié (20 comptes)
--   ECRITURES     écritures comptables (2 000 générées)
--   HEARTBEAT     une ligne par itération de la charge continue
--
-- Usage    : sqlplus / as sysdba @00_creer_schema_compta.sql <mdp_compta_user>
-- Résultat : schéma créé et rempli. ATTENTION : recrée les tables.
-- =============================================================================
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = SERVICE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  PROCEDURE creer_si_absent(p_nom VARCHAR2, p_ddl VARCHAR2) IS
    v_nb NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM dba_users WHERE username = p_nom;
    IF v_nb = 0 THEN EXECUTE IMMEDIATE p_ddl; DBMS_OUTPUT.PUT_LINE('Utilisateur ' || p_nom || ' créé.'); END IF;
  END;
BEGIN
  creer_si_absent('SERVICE_APP', 'CREATE USER service_app NO AUTHENTICATION
                   DEFAULT TABLESPACE ts_service QUOTA UNLIMITED ON ts_service');
  creer_si_absent('COMPTA_USER', 'CREATE USER compta_user IDENTIFIED BY "&1"
                   DEFAULT TABLESPACE ts_service');
END;
/
GRANT CREATE SESSION TO compta_user;

ALTER SESSION SET CURRENT_SCHEMA = SERVICE_APP;

BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = 'SERVICE_APP') LOOP
    EXECUTE IMMEDIATE 'DROP TABLE service_app.' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

CREATE TABLE comptes (
  id_compte NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_comptes PRIMARY KEY,
  numero    VARCHAR2(10) NOT NULL CONSTRAINT uq_comptes_numero UNIQUE,
  libelle   VARCHAR2(80) NOT NULL,
  classe    NUMBER(1)    NOT NULL CONSTRAINT ck_comptes_classe CHECK (classe BETWEEN 1 AND 7)
);

CREATE TABLE ecritures (
  id_ecriture   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_ecritures PRIMARY KEY,
  id_compte     NUMBER NOT NULL CONSTRAINT fk_ecritures_compte REFERENCES comptes (id_compte),
  date_ecriture DATE   DEFAULT SYSDATE NOT NULL,
  libelle       VARCHAR2(120) NOT NULL,
  debit         NUMBER(12,2) DEFAULT 0 NOT NULL CONSTRAINT ck_ecr_debit  CHECK (debit  >= 0),
  credit        NUMBER(12,2) DEFAULT 0 NOT NULL CONSTRAINT ck_ecr_credit CHECK (credit >= 0)
);
CREATE INDEX ix_ecritures_compte ON ecritures (id_compte);

-- Une ligne par seconde pendant la charge continue
CREATE TABLE heartbeat (
  id_heartbeat NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_heartbeat PRIMARY KEY,
  horodatage   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  nb_ecritures NUMBER,          -- résultat de la requête de lecture faite à cette itération
  solde_global NUMBER(14,2)
);

-- Données : plan de comptes simplifié + 2 000 écritures
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(80);
  c_comptes t_liste := t_liste(
    '101000|Capital|1','164000|Emprunts|1','211000|Terrains|2','213000|Constructions|2','218300|Matériel informatique|2',
    '401000|Fournisseurs|4','411000|Clients|4','421000|Personnel - rémunérations|4','445660|TVA déductible|4','445710|TVA collectée|4',
    '512000|Banque|5','530000|Caisse|5','604000|Achats de prestations (billets, hôtels)|6','606000|Fournitures|6',
    '613200|Locations immobilières|6','625100|Voyages et déplacements|6','641000|Salaires|6','706000|Prestations de services (voyages vendus)|7',
    '708000|Produits annexes|7','768000|Produits financiers|7');
  v_montant NUMBER;
  v_nb_comptes PLS_INTEGER := c_comptes.COUNT;   -- .COUNT n'est pas utilisable dans un ordre SQL
BEGIN
  DBMS_RANDOM.SEED(2026);
  FOR i IN 1 .. c_comptes.COUNT LOOP
    INSERT INTO comptes (numero, libelle, classe)
    VALUES (REGEXP_SUBSTR(c_comptes(i), '[^|]+', 1, 1), REGEXP_SUBSTR(c_comptes(i), '[^|]+', 1, 2),
            TO_NUMBER(REGEXP_SUBSTR(c_comptes(i), '[^|]+', 1, 3)));
  END LOOP;
  FOR i IN 1 .. 2000 LOOP
    v_montant := ROUND(DBMS_RANDOM.VALUE(50, 20000), 2);
    INSERT INTO ecritures (id_compte, date_ecriture, libelle, debit, credit)
    VALUES (TRUNC(DBMS_RANDOM.VALUE(1, v_nb_comptes + 1)),
            TRUNC(SYSDATE) - TRUNC(DBMS_RANDOM.VALUE(0, 365)),
            'Écriture générée n°' || i,
            CASE WHEN MOD(i, 2) = 0 THEN v_montant ELSE 0 END,
            CASE WHEN MOD(i, 2) = 1 THEN v_montant ELSE 0 END);
  END LOOP;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Comptabilité : ' || c_comptes.COUNT || ' comptes, 2000 écritures.');
END;
/

-- Droits du compte applicatif : lire et écrire les écritures, écrire le heartbeat
GRANT SELECT ON comptes TO compta_user;
GRANT SELECT, INSERT ON ecritures TO compta_user;
GRANT SELECT, INSERT ON heartbeat TO compta_user;

EXIT
