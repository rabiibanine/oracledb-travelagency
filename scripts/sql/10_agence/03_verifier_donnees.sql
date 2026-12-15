-- =============================================================================
-- 03_verifier_donnees.sql : contrôle du schéma AGENCE_APP après génération.
--
-- Vérifie : nombre de lignes par table (>= 1 000 au total exigé), cohérence
-- des places restantes, réservations confirmées entièrement payées, absence
-- de surpaiement, et affiche quelques statistiques pour le rapport.
-- Usage    : sqlplus / as sysdba @03_verifier_donnees.sql
-- Résultat : chaque contrôle affiche OK, sinon le nombre d'anomalies.
-- =============================================================================
SET LINESIZE 160 PAGESIZE 100 FEEDBACK OFF
COLUMN table_name FORMAT A20
COLUMN controle   FORMAT A55
COLUMN resultat   FORMAT A12
COLUMN continent  FORMAT A10
COLUMN statut     FORMAT A12

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED
ALTER SESSION SET CURRENT_SCHEMA = AGENCE_APP;

PROMPT === Nombre de lignes par table ===
SELECT 'DESTINATIONS' AS table_name, COUNT(*) AS lignes FROM destinations UNION ALL
SELECT 'CLIENTS',            COUNT(*) FROM clients      UNION ALL
SELECT 'VOYAGES',            COUNT(*) FROM voyages      UNION ALL
SELECT 'RESERVATIONS',       COUNT(*) FROM reservations UNION ALL
SELECT 'PAIEMENTS',          COUNT(*) FROM paiements    UNION ALL
SELECT 'RESERVATIONS_AUDIT', COUNT(*) FROM reservations_audit;

PROMPT === Contrôles de cohérence ===
WITH c AS (
  -- 1. places_restantes = capacité - places réservées (hors annulations)
  SELECT 'Places restantes cohérentes avec les réservations' AS controle,
         COUNT(*) AS anomalies
  FROM   voyages v
  WHERE  v.places_restantes <> v.capacite -
         (SELECT NVL(SUM(r.nb_places), 0) FROM reservations r
          WHERE  r.id_voyage = v.id_voyage AND r.statut <> 'ANNULEE')
  UNION ALL
  -- 2. montant_total = nb_places x prix unitaire
  SELECT 'Montant des réservations = places x prix', COUNT(*)
  FROM   reservations r JOIN voyages v ON v.id_voyage = r.id_voyage
  WHERE  r.montant_total <> r.nb_places * v.prix_unitaire
  UNION ALL
  -- 3. toute réservation confirmée est entièrement payée
  SELECT 'Réservations confirmées entièrement payées', COUNT(*)
  FROM   reservations r
  WHERE  r.statut = 'CONFIRMEE'
  AND    r.montant_total <> (SELECT NVL(SUM(p.montant), 0) FROM paiements p
                             WHERE p.id_reservation = r.id_reservation)
  UNION ALL
  -- 4. aucune réservation payée plus que son montant
  SELECT 'Aucun surpaiement', COUNT(*)
  FROM   reservations r
  WHERE  (SELECT NVL(SUM(p.montant), 0) FROM paiements p
          WHERE p.id_reservation = r.id_reservation) > r.montant_total
  UNION ALL
  -- 5. aucun voyage passé avec une réservation en attente
  SELECT 'Pas de réservation en attente sur un voyage passé', COUNT(*)
  FROM   reservations r JOIN voyages v ON v.id_voyage = r.id_voyage
  WHERE  r.statut = 'EN_ATTENTE' AND v.date_depart < TRUNC(SYSDATE)
)
SELECT controle, CASE WHEN anomalies = 0 THEN 'OK' ELSE anomalies || ' anomalies' END AS resultat
FROM c;

PROMPT === Réservations par statut ===
SELECT statut, COUNT(*) AS nb, SUM(nb_places) AS places, SUM(montant_total) AS montant
FROM reservations GROUP BY statut ORDER BY statut;

PROMPT === Chiffre d'affaires confirmé par continent ===
SELECT d.continent, COUNT(*) AS reservations, SUM(r.montant_total) AS chiffre_affaires
FROM   reservations r
JOIN   voyages v      ON v.id_voyage = r.id_voyage
JOIN   destinations d ON d.id_destination = v.id_destination
WHERE  r.statut = 'CONFIRMEE'
GROUP  BY d.continent ORDER BY chiffre_affaires DESC;

EXIT
