-- =============================================================================
-- 21_creer_triggers.sql : triggers métier de AGENCE_APP (phase 3).
--
--   TRG_RESA_CONTROLE   BEFORE INSERT ON reservations (ligne)
--                       refuse un voyage déjà parti (-20010) ou sans assez de
--                       places (-20011) ; calcule le montant s'il est absent.
--   TRG_RESA_PLACES     AFTER INSERT OR UPDATE OF statut, nb_places (ligne)
--                       tient à jour VOYAGES.places_restantes.
--   TRG_RESA_AUDIT      AFTER INSERT OR UPDATE OR DELETE (ligne)
--                       écrit chaque modification dans RESERVATIONS_AUDIT.
--   TRG_PAIEMENT_CONTROLE BEFORE INSERT ON paiements (ligne)
--                       refuse un paiement sur une réservation annulée (-20020).
--
-- Les contrôles sont dans les triggers (et pas seulement dans PKG_AGENCE) pour
-- s'appliquer aussi aux INSERT/UPDATE faits directement par un développeur.
-- Aucun trigger ne lit la table sur laquelle il est posé (évite ORA-04091,
-- « table en mutation »).
--
-- Usage    : sqlplus / as sysdba @21_creer_triggers.sql
-- Résultat : 4 triggers activés.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

CREATE OR REPLACE TRIGGER trg_resa_controle
BEFORE INSERT ON reservations
FOR EACH ROW
DECLARE
  v_depart voyages.date_depart%TYPE;
  v_places voyages.places_restantes%TYPE;
  v_prix   voyages.prix_unitaire%TYPE;
BEGIN
  SELECT date_depart, places_restantes, prix_unitaire
  INTO   v_depart, v_places, v_prix
  FROM   voyages WHERE id_voyage = :NEW.id_voyage;

  IF v_depart < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20010, 'Le voyage ' || :NEW.id_voyage || ' est déjà parti');
  END IF;
  IF :NEW.statut <> 'ANNULEE' AND :NEW.nb_places > v_places THEN
    RAISE_APPLICATION_ERROR(-20011, 'Places insuffisantes : ' || v_places
                            || ' disponible(s), ' || :NEW.nb_places || ' demandée(s)');
  END IF;
  -- Montant par défaut si l'INSERT ne le fournit pas (sans remise)
  IF :NEW.montant_total IS NULL THEN
    :NEW.montant_total := v_prix * :NEW.nb_places;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_resa_places
AFTER INSERT OR UPDATE OF statut, nb_places ON reservations
FOR EACH ROW
DECLARE
  -- Places "consommées" avant et après la modification (0 si annulée)
  v_avant NUMBER := 0;
  v_apres NUMBER := 0;
BEGIN
  IF UPDATING AND :OLD.statut <> 'ANNULEE' THEN v_avant := :OLD.nb_places; END IF;
  IF :NEW.statut <> 'ANNULEE' THEN v_apres := :NEW.nb_places; END IF;
  IF v_apres <> v_avant THEN
    -- La contrainte CK_VOYAGES_PLACES (0 <= places <= capacité) bloque tout
    -- dépassement, y compris quand une annulation est réactivée.
    UPDATE voyages SET places_restantes = places_restantes - (v_apres - v_avant)
    WHERE  id_voyage = :NEW.id_voyage;
  END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_resa_audit
AFTER INSERT OR UPDATE OR DELETE ON reservations
FOR EACH ROW
DECLARE
  -- INSERTING / UPDATING sont des prédicats PL/SQL : ils ne peuvent pas être
  -- utilisés dans l'ordre SQL, on calcule donc l'opération avant.
  v_operation reservations_audit.operation%TYPE;
BEGIN
  v_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  INSERT INTO reservations_audit (id_reservation, operation, ancien_statut, nouveau_statut, utilisateur)
  VALUES (NVL(:NEW.id_reservation, :OLD.id_reservation),
          v_operation,
          :OLD.statut, :NEW.statut,
          SYS_CONTEXT('USERENV', 'SESSION_USER'));   -- le vrai utilisateur connecté
END;
/

CREATE OR REPLACE TRIGGER trg_paiement_controle
BEFORE INSERT ON paiements
FOR EACH ROW
DECLARE
  v_statut reservations.statut%TYPE;
BEGIN
  SELECT statut INTO v_statut FROM reservations WHERE id_reservation = :NEW.id_reservation;
  IF v_statut = 'ANNULEE' THEN
    RAISE_APPLICATION_ERROR(-20020, 'Paiement refusé : la réservation '
                            || :NEW.id_reservation || ' est annulée');
  END IF;
END;
/

-- Un trigger ou package invalide ne fait pas échouer CREATE (simple
-- avertissement) : on vérifie explicitement qu'il n'y a aucune erreur.
DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_errors WHERE owner = 'AGENCE_APP' AND name LIKE 'TRG\_%' ESCAPE '\';
  IF v_nb > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, v_nb || ' erreur(s) de compilation dans AGENCE_APP (voir DBA_ERRORS)');
  END IF;
END;
/

PROMPT === Triggers de AGENCE_APP ===
COLUMN trigger_name FORMAT A25
COLUMN table_name   FORMAT A15
COLUMN status       FORMAT A10
SELECT trigger_name, table_name, status FROM dba_triggers WHERE owner = 'AGENCE_APP' ORDER BY 1;

EXIT
