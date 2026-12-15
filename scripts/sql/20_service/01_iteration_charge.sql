-- =============================================================================
-- 01_iteration_charge.sql : UNE itération de la charge continue sur SERVICE_PDB.
--
-- Exécuté en boucle (une fois par seconde) par 06_charge_continue.sh avec le
-- compte COMPTA_USER : une lecture (agrégat sur les écritures), une écriture
-- comptable, une ligne HEARTBEAT, COMMIT. Affiche une ligne de suivi.
-- =============================================================================
SET SERVEROUTPUT ON FEEDBACK OFF HEADING OFF
WHENEVER SQLERROR EXIT FAILURE
DECLARE
  v_nb    NUMBER;
  v_solde NUMBER;
BEGIN
  -- Requête de lecture : nombre d'écritures et solde global
  SELECT COUNT(*), SUM(debit - credit) INTO v_nb, v_solde FROM service_app.ecritures;
  -- Écriture : une petite opération de caisse (compte 530000)
  INSERT INTO service_app.ecritures (id_compte, libelle, debit)
  SELECT id_compte, 'Charge continue', ROUND(DBMS_RANDOM.VALUE(1, 100), 2)
  FROM service_app.comptes WHERE numero = '530000';
  INSERT INTO service_app.heartbeat (nb_ecritures, solde_global) VALUES (v_nb, v_solde);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSTIMESTAMP, 'HH24:MI:SS') || '  SERVICE_PDB OK  écritures=' || v_nb
                       || '  solde=' || TO_CHAR(v_solde, 'FM999999990.00'));
END;
/
EXIT
