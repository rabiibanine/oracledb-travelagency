-- =============================================================================
-- 20_creer_package.sql : package PKG_AGENCE (automatisation, phase 3).
--
-- Regroupe la logique métier de l'agence :
--   Fonctions   f_prix_total          prix d'une réservation avec remises
--               f_places_disponibles  places restantes d'un voyage
--               f_reste_a_payer       montant restant dû sur une réservation
--   Procédures  p_creer_reservation   réserve des places (verrou sur le voyage)
--               p_enregistrer_paiement enregistre un paiement, confirme si soldé
--               p_annuler_reservation annule (les places sont rendues par trigger)
--               p_expirer_reservations CURSEUR FOR UPDATE : annule les réservations
--                                      en attente, impayées, à moins de 7 jours du départ
--               p_rapport_mensuel     CURSEUR PARAMÉTRÉ : chiffre d'affaires par
--                                      destination pour un mois -> RAPPORTS_MENSUELS
--
-- Codes d'erreur métier (RAISE_APPLICATION_ERROR) :
--   -20001 client inconnu        -20002 voyage inconnu      -20003 réservation inconnue
--   -20010 voyage déjà parti     -20011 places insuffisantes
--   -20020 paiement sur réservation annulée                 -20021 surpaiement
--   -20030 réservation déjà annulée
--
-- Prérequis : tables de la phase 1.
-- Usage     : sqlplus / as sysdba @20_creer_package.sql
-- Résultat  : table RAPPORTS_MENSUELS + package PKG_AGENCE valide.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

-- Table de résultats du rapport mensuel (créée si absente)
DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_tables WHERE owner = 'AGENCE_APP' AND table_name = 'RAPPORTS_MENSUELS';
  IF v_nb = 0 THEN
    EXECUTE IMMEDIATE q'[
      CREATE TABLE agence_app.rapports_mensuels (
        mois             DATE          NOT NULL,   -- 1er jour du mois
        id_destination   NUMBER        NOT NULL,
        destination      VARCHAR2(130) NOT NULL,
        nb_reservations  NUMBER        NOT NULL,
        nb_places        NUMBER        NOT NULL,
        chiffre_affaires NUMBER(14,2)  NOT NULL,
        date_calcul      DATE DEFAULT SYSDATE NOT NULL,
        CONSTRAINT pk_rapports_mensuels PRIMARY KEY (mois, id_destination)
      )]';
    DBMS_OUTPUT.PUT_LINE('Table RAPPORTS_MENSUELS créée.');
  END IF;
END;
/

-- ============================================================== SPÉCIFICATION
CREATE OR REPLACE PACKAGE pkg_agence AS
  -- Prix total : prix unitaire x places, -5 % dès 3 places,
  -- -10 % si le client a déjà 3 réservations confirmées ou plus (cumul plafonné à 15 %)
  FUNCTION f_prix_total(p_id_voyage NUMBER, p_nb_places NUMBER, p_id_client NUMBER) RETURN NUMBER;
  FUNCTION f_places_disponibles(p_id_voyage NUMBER) RETURN NUMBER;
  FUNCTION f_reste_a_payer(p_id_reservation NUMBER) RETURN NUMBER;

  PROCEDURE p_creer_reservation(p_id_client NUMBER, p_id_voyage NUMBER,
                                p_nb_places NUMBER, p_id_reservation OUT NUMBER);
  PROCEDURE p_enregistrer_paiement(p_id_reservation NUMBER, p_montant NUMBER,
                                   p_mode VARCHAR2 DEFAULT 'CARTE');
  PROCEDURE p_annuler_reservation(p_id_reservation NUMBER);
  PROCEDURE p_expirer_reservations(p_jours_avant_depart NUMBER DEFAULT 7,
                                   p_nb_annulees OUT NUMBER);
  PROCEDURE p_rapport_mensuel(p_mois DATE);
END pkg_agence;
/

-- ============================================================== CORPS
CREATE OR REPLACE PACKAGE BODY pkg_agence AS

  FUNCTION f_prix_total(p_id_voyage NUMBER, p_nb_places NUMBER, p_id_client NUMBER) RETURN NUMBER IS
    v_prix   voyages.prix_unitaire%TYPE;
    v_fidele NUMBER;
    v_remise NUMBER := 0;
  BEGIN
    BEGIN
      SELECT prix_unitaire INTO v_prix FROM voyages WHERE id_voyage = p_id_voyage;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'Voyage ' || p_id_voyage || ' inconnu');
    END;
    SELECT COUNT(*) INTO v_fidele FROM reservations
    WHERE  id_client = p_id_client AND statut = 'CONFIRMEE';

    IF p_nb_places >= 3 THEN v_remise := v_remise + 0.05; END IF;  -- remise groupe
    IF v_fidele    >= 3 THEN v_remise := v_remise + 0.10; END IF;  -- remise fidélité
    RETURN ROUND(v_prix * p_nb_places * (1 - LEAST(v_remise, 0.15)), 2);
  END f_prix_total;

  FUNCTION f_places_disponibles(p_id_voyage NUMBER) RETURN NUMBER IS
    v_places voyages.places_restantes%TYPE;
  BEGIN
    SELECT places_restantes INTO v_places FROM voyages WHERE id_voyage = p_id_voyage;
    RETURN v_places;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20002, 'Voyage ' || p_id_voyage || ' inconnu');
  END f_places_disponibles;

  FUNCTION f_reste_a_payer(p_id_reservation NUMBER) RETURN NUMBER IS
    v_montant reservations.montant_total%TYPE;
    v_paye    NUMBER;
  BEGIN
    BEGIN
      SELECT montant_total INTO v_montant FROM reservations WHERE id_reservation = p_id_reservation;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20003, 'Réservation ' || p_id_reservation || ' inconnue');
    END;
    SELECT NVL(SUM(montant), 0) INTO v_paye FROM paiements WHERE id_reservation = p_id_reservation;
    RETURN v_montant - v_paye;
  END f_reste_a_payer;

  PROCEDURE p_creer_reservation(p_id_client NUMBER, p_id_voyage NUMBER,
                                p_nb_places NUMBER, p_id_reservation OUT NUMBER) IS
    v_nb      NUMBER;
    v_places  voyages.places_restantes%TYPE;
    v_montant NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM clients WHERE id_client = p_id_client;
    IF v_nb = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'Client ' || p_id_client || ' inconnu');
    END IF;
    -- Verrou sur la ligne du voyage : deux réservations simultanées sur le
    -- même voyage sont traitées l'une après l'autre (pas de surréservation).
    BEGIN
      SELECT places_restantes INTO v_places FROM voyages
      WHERE  id_voyage = p_id_voyage FOR UPDATE;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'Voyage ' || p_id_voyage || ' inconnu');
    END;
    -- Les contrôles (départ, places) et la mise à jour des places sont faits
    -- par les triggers : ils s'appliquent aussi aux INSERT directs.
    -- Montant calculé avant l'INSERT : f_prix_total lit RESERVATIONS
    v_montant := f_prix_total(p_id_voyage, p_nb_places, p_id_client);
    INSERT INTO reservations (id_client, id_voyage, nb_places, montant_total, statut)
    VALUES (p_id_client, p_id_voyage, p_nb_places, v_montant, 'EN_ATTENTE')
    RETURNING id_reservation INTO p_id_reservation;
  END p_creer_reservation;

  PROCEDURE p_enregistrer_paiement(p_id_reservation NUMBER, p_montant NUMBER,
                                   p_mode VARCHAR2 DEFAULT 'CARTE') IS
    v_reste NUMBER := f_reste_a_payer(p_id_reservation);
  BEGIN
    IF p_montant > v_reste THEN
      RAISE_APPLICATION_ERROR(-20021, 'Surpaiement : reste à payer ' || v_reste);
    END IF;
    -- Le trigger refuse un paiement sur une réservation annulée (-20020)
    INSERT INTO paiements (id_reservation, montant, mode_paiement)
    VALUES (p_id_reservation, p_montant, p_mode);
    -- Réservation entièrement payée : elle devient confirmée
    IF p_montant = v_reste THEN
      UPDATE reservations SET statut = 'CONFIRMEE'
      WHERE  id_reservation = p_id_reservation AND statut = 'EN_ATTENTE';
    END IF;
  END p_enregistrer_paiement;

  PROCEDURE p_annuler_reservation(p_id_reservation NUMBER) IS
    v_statut reservations.statut%TYPE;
  BEGIN
    SELECT statut INTO v_statut FROM reservations
    WHERE  id_reservation = p_id_reservation FOR UPDATE;
    IF v_statut = 'ANNULEE' THEN
      RAISE_APPLICATION_ERROR(-20030, 'Réservation ' || p_id_reservation || ' déjà annulée');
    END IF;
    -- Le trigger TRG_RESA_PLACES rend les places au voyage
    UPDATE reservations SET statut = 'ANNULEE' WHERE id_reservation = p_id_reservation;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Réservation ' || p_id_reservation || ' inconnue');
  END p_annuler_reservation;

  PROCEDURE p_expirer_reservations(p_jours_avant_depart NUMBER DEFAULT 7,
                                   p_nb_annulees OUT NUMBER) IS
    -- Curseur explicite FOR UPDATE : réservations en attente, sans aucun
    -- paiement, dont le voyage part dans moins de p_jours_avant_depart jours.
    -- Les places ainsi libérées peuvent être revendues.
    CURSOR c_a_expirer IS
      SELECT r.id_reservation
      FROM   reservations r
      JOIN   voyages v ON v.id_voyage = r.id_voyage
      WHERE  r.statut = 'EN_ATTENTE'
      AND    v.date_depart <= TRUNC(SYSDATE) + p_jours_avant_depart
      AND    NOT EXISTS (SELECT 1 FROM paiements p WHERE p.id_reservation = r.id_reservation)
      FOR UPDATE OF r.statut;
  BEGIN
    p_nb_annulees := 0;
    FOR r IN c_a_expirer LOOP
      UPDATE reservations SET statut = 'ANNULEE' WHERE CURRENT OF c_a_expirer;
      p_nb_annulees := p_nb_annulees + 1;
    END LOOP;
  END p_expirer_reservations;

  PROCEDURE p_rapport_mensuel(p_mois DATE) IS
    -- Curseur paramétré : réservations confirmées d'un mois de départ,
    -- regroupées par destination
    CURSOR c_ca(p_debut DATE) IS
      SELECT d.id_destination,
             d.pays || ' - ' || d.ville AS destination,
             COUNT(*)                   AS nb_reservations,
             SUM(r.nb_places)           AS nb_places,
             SUM(r.montant_total)       AS chiffre_affaires
      FROM   reservations r
      JOIN   voyages v      ON v.id_voyage = r.id_voyage
      JOIN   destinations d ON d.id_destination = v.id_destination
      WHERE  r.statut = 'CONFIRMEE'
      AND    v.date_depart >= p_debut AND v.date_depart < ADD_MONTHS(p_debut, 1)
      GROUP  BY d.id_destination, d.pays, d.ville
      ORDER  BY chiffre_affaires DESC;
    v_debut DATE := TRUNC(p_mois, 'MM');
    v_ligne c_ca%ROWTYPE;
    v_total NUMBER := 0;
  BEGIN
    DELETE FROM rapports_mensuels WHERE mois = v_debut;  -- recalcul du mois
    OPEN c_ca(v_debut);
    LOOP
      FETCH c_ca INTO v_ligne;
      EXIT WHEN c_ca%NOTFOUND;
      INSERT INTO rapports_mensuels (mois, id_destination, destination,
                                     nb_reservations, nb_places, chiffre_affaires)
      VALUES (v_debut, v_ligne.id_destination, v_ligne.destination,
              v_ligne.nb_reservations, v_ligne.nb_places, v_ligne.chiffre_affaires);
      v_total := v_total + v_ligne.chiffre_affaires;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Rapport ' || TO_CHAR(v_debut, 'MM/YYYY') || ' : '
                         || c_ca%ROWCOUNT || ' destinations, CA ' || v_total);
    CLOSE c_ca;
  END p_rapport_mensuel;

END pkg_agence;
/
SHOW ERRORS PACKAGE BODY pkg_agence

-- Un trigger ou package invalide ne fait pas échouer CREATE (simple
-- avertissement) : on vérifie explicitement qu'il n'y a aucune erreur.
DECLARE v_nb NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_nb FROM dba_errors WHERE owner = 'AGENCE_APP' AND name = 'PKG_AGENCE';
  IF v_nb > 0 THEN
    RAISE_APPLICATION_ERROR(-20999, v_nb || ' erreur(s) de compilation dans AGENCE_APP (voir DBA_ERRORS)');
  END IF;
END;
/

EXIT
