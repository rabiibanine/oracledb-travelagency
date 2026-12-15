-- =============================================================================
-- 23_tester_plsql.sql : tests de PKG_AGENCE et des triggers (phase 3).
--
-- Exécuté avec le compte AGENCE_DEV (prouve aussi que le rôle DEV peut
-- utiliser le package). Chaque test affiche [OK] ou [ÉCHEC].
-- Tout est annulé à la fin (ROLLBACK) : les données ne changent pas.
--
-- Usage    : via ./scripts/shell/05_tester_plsql.sh
-- Résultat : dernière ligne "Tous les tests PL/SQL sont passés."
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF LINESIZE 200
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

DECLARE
  v_echecs    NUMBER := 0;
  v_voyage    NUMBER;   -- voyage futur avec assez de places
  v_passe     NUMBER;   -- voyage déjà parti
  v_proche    NUMBER;   -- voyage partant dans moins de 7 jours
  v_client    NUMBER;   -- client sans réservation confirmée
  v_fidele    NUMBER;   -- client avec au moins 3 réservations confirmées
  v_prix      NUMBER;
  v_places0   NUMBER;
  v_resa      NUMBER;
  v_resa2     NUMBER;
  v_nb        NUMBER;
  v_statut    VARCHAR2(12);

  PROCEDURE verifier(p_test VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      DBMS_OUTPUT.PUT_LINE('[OK]     ' || p_test);
    ELSE
      DBMS_OUTPUT.PUT_LINE('[ÉCHEC]  ' || p_test);
      v_echecs := v_echecs + 1;
    END IF;
  END;

  -- Vérifie qu'un bloc lève l'erreur attendue : on passe le SQLCODE obtenu
  PROCEDURE verifier_erreur(p_test VARCHAR2, p_attendu NUMBER, p_obtenu NUMBER) IS
  BEGIN
    verifier(p_test || ' (attendu ' || p_attendu || ', obtenu ' || p_obtenu || ')',
             p_obtenu = p_attendu);
  END;
BEGIN
  -- Jeu de test choisi dans les données générées
  SELECT MIN(id_voyage) INTO v_voyage FROM voyages
  WHERE  date_depart > SYSDATE + 30 AND places_restantes >= 10;
  SELECT MIN(id_voyage) INTO v_passe  FROM voyages WHERE date_depart < SYSDATE - 30;
  SELECT MIN(id_client) INTO v_client FROM clients c
  WHERE  NOT EXISTS (SELECT 1 FROM reservations r WHERE r.id_client = c.id_client AND r.statut = 'CONFIRMEE');
  SELECT MIN(id_client) INTO v_fidele FROM (
    SELECT id_client FROM reservations WHERE statut = 'CONFIRMEE'
    GROUP BY id_client HAVING COUNT(*) >= 3);
  SELECT prix_unitaire, places_restantes INTO v_prix, v_places0 FROM voyages WHERE id_voyage = v_voyage;
  DBMS_OUTPUT.PUT_LINE('Jeu de test : voyage ' || v_voyage || ' (' || v_places0 || ' places, '
    || v_prix || ' / pers.), voyage passé ' || v_passe || ', client ' || v_client || ', client fidèle ' || v_fidele);
  DBMS_OUTPUT.PUT_LINE('--- Fonctions');

  verifier('f_prix_total sans remise = prix x 2',
           pkg_agence.f_prix_total(v_voyage, 2, v_client) = v_prix * 2);
  verifier('f_prix_total remise groupe 5 % dès 3 places',
           pkg_agence.f_prix_total(v_voyage, 3, v_client) = ROUND(v_prix * 3 * 0.95, 2));
  verifier('f_prix_total groupe + fidélité plafonné à 15 %',
           pkg_agence.f_prix_total(v_voyage, 3, v_fidele) = ROUND(v_prix * 3 * 0.85, 2));

  DBMS_OUTPUT.PUT_LINE('--- Réservation (procédure + triggers)');
  pkg_agence.p_creer_reservation(v_client, v_voyage, 2, v_resa);
  verifier('Réservation créée en EN_ATTENTE',
           pkg_agence.f_reste_a_payer(v_resa) = v_prix * 2);
  verifier('Trigger : places du voyage diminuées de 2',
           pkg_agence.f_places_disponibles(v_voyage) = v_places0 - 2);
  SELECT COUNT(*) INTO v_nb FROM reservations_audit
  WHERE  id_reservation = v_resa AND operation = 'INSERT' AND utilisateur = 'AGENCE_DEV';
  verifier('Trigger : ligne d''audit INSERT au nom de AGENCE_DEV', v_nb = 1);

  BEGIN
    pkg_agence.p_creer_reservation(v_client, v_voyage, v_places0, v_resa2);
    verifier_erreur('Surréservation refusée', -20011, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('Surréservation refusée', -20011, SQLCODE);
  END;
  BEGIN
    pkg_agence.p_creer_reservation(v_client, v_passe, 1, v_resa2);
    verifier_erreur('Réservation sur un voyage parti refusée', -20010, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('Réservation sur un voyage parti refusée', -20010, SQLCODE);
  END;
  BEGIN
    -- INSERT direct, sans passer par le package : le trigger contrôle quand même
    INSERT INTO reservations (id_client, id_voyage, nb_places) VALUES (v_client, v_passe, 1);
    verifier_erreur('INSERT direct sur voyage parti refusé par le trigger', -20010, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('INSERT direct sur voyage parti refusé par le trigger', -20010, SQLCODE);
  END;

  DBMS_OUTPUT.PUT_LINE('--- Paiements');
  pkg_agence.p_enregistrer_paiement(v_resa, v_prix, 'CARTE');
  SELECT statut INTO v_statut FROM reservations WHERE id_reservation = v_resa;
  verifier('Paiement partiel : reste EN_ATTENTE', v_statut = 'EN_ATTENTE');
  BEGIN
    pkg_agence.p_enregistrer_paiement(v_resa, v_prix * 5, 'CARTE');
    verifier_erreur('Surpaiement refusé', -20021, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('Surpaiement refusé', -20021, SQLCODE);
  END;
  pkg_agence.p_enregistrer_paiement(v_resa, v_prix, 'VIREMENT');
  SELECT statut INTO v_statut FROM reservations WHERE id_reservation = v_resa;
  verifier('Paiement du solde : réservation CONFIRMEE', v_statut = 'CONFIRMEE');

  DBMS_OUTPUT.PUT_LINE('--- Annulation');
  pkg_agence.p_creer_reservation(v_client, v_voyage, 3, v_resa2);
  pkg_agence.p_annuler_reservation(v_resa2);
  verifier('Annulation : les 3 places sont rendues',
           pkg_agence.f_places_disponibles(v_voyage) = v_places0 - 2);
  BEGIN
    pkg_agence.p_enregistrer_paiement(v_resa2, 10, 'CARTE');
    verifier_erreur('Paiement sur réservation annulée refusé', -20020, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('Paiement sur réservation annulée refusé', -20020, SQLCODE);
  END;
  BEGIN
    pkg_agence.p_annuler_reservation(v_resa2);
    verifier_erreur('Double annulation refusée', -20030, 0);
  EXCEPTION WHEN OTHERS THEN verifier_erreur('Double annulation refusée', -20030, SQLCODE);
  END;
  SELECT COUNT(*) INTO v_nb FROM reservations_audit
  WHERE  id_reservation = v_resa2 AND operation = 'UPDATE' AND nouveau_statut = 'ANNULEE';
  verifier('Trigger : annulation tracée dans l''audit', v_nb = 1);

  DBMS_OUTPUT.PUT_LINE('--- Curseurs');
  -- Voyage qui part dans 3 jours, avec une réservation impayée : doit expirer
  SELECT MIN(id_voyage) INTO v_proche FROM voyages
  WHERE  date_depart BETWEEN TRUNC(SYSDATE) AND TRUNC(SYSDATE) + 6 AND places_restantes >= 1;
  IF v_proche IS NULL THEN
    UPDATE voyages SET date_depart = TRUNC(SYSDATE) + 3, date_retour = TRUNC(SYSDATE) + 10
    WHERE  id_voyage = v_voyage;
    v_proche := v_voyage;
  END IF;
  pkg_agence.p_creer_reservation(v_client, v_proche, 1, v_resa2);
  pkg_agence.p_expirer_reservations(7, v_nb);
  SELECT statut INTO v_statut FROM reservations WHERE id_reservation = v_resa2;
  verifier('p_expirer_reservations annule l''impayé proche du départ (' || v_nb || ' annulée(s))',
           v_statut = 'ANNULEE');
  SELECT statut INTO v_statut FROM reservations WHERE id_reservation = v_resa;
  verifier('p_expirer_reservations ne touche pas une réservation payée', v_statut = 'CONFIRMEE');

  pkg_agence.p_rapport_mensuel(ADD_MONTHS(SYSDATE, -1));
  SELECT COUNT(*) INTO v_nb FROM rapports_mensuels WHERE mois = TRUNC(ADD_MONTHS(SYSDATE, -1), 'MM');
  verifier('p_rapport_mensuel remplit RAPPORTS_MENSUELS (' || v_nb || ' destinations)', v_nb > 0);

  ROLLBACK;   -- aucune trace des tests
  DBMS_OUTPUT.PUT_LINE('---');
  IF v_echecs = 0 THEN
    DBMS_OUTPUT.PUT_LINE('Tous les tests PL/SQL sont passés.');
  ELSE
    DBMS_OUTPUT.PUT_LINE(v_echecs || ' test(s) PL/SQL en échec.');
  END IF;
END;
/
EXIT
