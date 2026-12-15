-- =============================================================================
-- 01_demo_plsql.sql : démonstration rapide de l'automatisation PL/SQL, avec le
-- compte AGENCE_DEV (soutenance).
--
--   1. réservation via PKG_AGENCE : places, montant et journal d'audit
--   2. surréservation refusée par le paquetage / le déclencheur
--   3. ROLLBACK : la démonstration ne modifie pas les données
-- Usage : lancé par demo/01_demo.sh (connexion AGENCE_DEV sur AGENCE_PDB)
-- =============================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF
DECLARE
  v_voyage  NUMBER;
  v_resa    NUMBER;
  v_montant NUMBER;
  v_audit   VARCHAR2(200);
BEGIN
  SELECT MIN(id_voyage) INTO v_voyage FROM agence_app.voyages
  WHERE date_depart > SYSDATE + 30 AND places_restantes BETWEEN 4 AND 20;

  DBMS_OUTPUT.PUT_LINE('Voyage ' || v_voyage || ' : '
    || agence_app.pkg_agence.f_places_disponibles(v_voyage) || ' places disponibles');

  agence_app.pkg_agence.p_creer_reservation(1, v_voyage, 2, v_resa);
  SELECT montant_total INTO v_montant FROM agence_app.reservations WHERE id_reservation = v_resa;
  DBMS_OUTPUT.PUT_LINE('Réservation ' || v_resa || ' créée : 2 places, montant ' || v_montant
    || ' ; il reste ' || agence_app.pkg_agence.f_places_disponibles(v_voyage) || ' places');

  SELECT operation || ' par ' || utilisateur || ', statut ' || nouveau_statut INTO v_audit
  FROM agence_app.reservations_audit WHERE id_reservation = v_resa;
  DBMS_OUTPUT.PUT_LINE('Journal d''audit (déclencheur) : ' || v_audit);

  BEGIN
    agence_app.pkg_agence.p_creer_reservation(2, v_voyage, 10, v_resa);
    DBMS_OUTPUT.PUT_LINE('ERREUR : la surréservation aurait dû être refusée');
  EXCEPTION
    WHEN OTHERS THEN
      -- Première ligne seulement : la pile d'erreurs (ORA-06512, ORA-04088) n'intéresse pas le jury
      DBMS_OUTPUT.PUT_LINE('Surréservation refusée : ' || REGEXP_SUBSTR(SQLERRM, '[^' || CHR(10) || ']+'));
  END;
  ROLLBACK;
  DBMS_OUTPUT.PUT_LINE('ROLLBACK : données inchangées');
END;
/
EXIT
