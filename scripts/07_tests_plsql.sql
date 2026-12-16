-- =============================================================================
-- 07_tests_plsql.sql : montre le package et les triggers en action, avec le
-- compte développeur AGENCE_DEV (ce qui prouve aussi que son rôle suffit).
--
-- Chaque étape annonce le résultat attendu. Tout est annulé à la fin
-- (ROLLBACK) : les données ne changent pas.
--
-- Lancer : sqlplus / as sysdba @/scripts/07_tests_plsql.sql
-- =============================================================================
CONNECT agence_dev/"Dev_Agence2026"@localhost:1521/agence_pdb
-- Évite d'écrire "agence_app." devant chaque table
ALTER SESSION SET CURRENT_SCHEMA = agence_app;
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF LINESIZE 150
WHENEVER SQLERROR CONTINUE

-- Choix des données de test. COLUMN ... NEW_VALUE range le résultat d'une
-- requête dans une variable SQL*Plus (&voyage, &passe...).
COLUMN voyage_futur NEW_VALUE voyage
COLUMN voyage_parti NEW_VALUE passe
COLUMN utilisateur FORMAT A15
SELECT MIN(id_voyage) AS voyage_futur FROM voyages WHERE date_depart > SYSDATE + 30 AND places_restantes >= 10;
SELECT MIN(id_voyage) AS voyage_parti FROM voyages WHERE date_depart < SYSDATE;

PROMPT
PROMPT === Le voyage de test avant toute réservation ===
SELECT id_voyage, TO_CHAR(date_depart, 'DD/MM/YYYY') AS depart, prix, places_restantes
FROM voyages WHERE id_voyage = &voyage;

PROMPT === 1. FONCTION f_prix_total : 3 places pour le client 1 (remise groupe -5 %) ===
SELECT pkg_agence.f_prix_total(&voyage, 3, 1) AS prix_3_places FROM dual;

PROMPT === 2. PROCÉDURE p_creer_reservation : 2 places (attendu : places_restantes - 2) ===
VARIABLE id NUMBER
EXEC pkg_agence.p_creer_reservation(1, &voyage, 2, :id)
PRINT id
SELECT id_voyage, places_restantes FROM voyages WHERE id_voyage = &voyage;

PROMPT === 3. TRIGGER d'audit : une ligne INSERT au nom de AGENCE_DEV ===
SELECT id_reservation, operation, nouveau_statut, utilisateur FROM reservations_audit
WHERE  id_reservation = :id;

PROMPT === 4. TRIGGER de contrôle : 99 places, attendu ORA-20011 (places insuffisantes) ===
INSERT INTO reservations (id_client, id_voyage, nb_places, montant) VALUES (1, &voyage, 99, 0);

PROMPT === 5. TRIGGER de contrôle : voyage déjà parti, attendu ORA-20010 ===
PROMPT     (INSERT direct, sans le package : le trigger contrôle quand même)
INSERT INTO reservations (id_client, id_voyage, nb_places, montant) VALUES (1, &passe, 1, 0);

PROMPT === 6. PROCÉDURE p_annuler_reservation : les places sont rendues ===
EXEC pkg_agence.p_annuler_reservation(:id)
SELECT id_voyage, places_restantes FROM voyages WHERE id_voyage = &voyage;
PROMPT     Annuler une 2e fois : attendu ORA-20030
EXEC pkg_agence.p_annuler_reservation(:id)

PROMPT === 7. CURSEUR EXPLICITE p_expirer_reservations (départ dans 7 jours ou moins) ===
DECLARE
  n NUMBER;
BEGIN
  pkg_agence.p_expirer_reservations(n);
  DBMS_OUTPUT.PUT_LINE(n || ' réservation(s) en attente annulée(s)');
END;
/

PROMPT === 8. CURSEUR en boucle FOR p_rapport_destinations : top 5 du chiffre d'affaires ===
EXEC pkg_agence.p_rapport_destinations

ROLLBACK;
PROMPT
PROMPT ROLLBACK : toutes les modifications de ce test sont annulées.
EXIT
