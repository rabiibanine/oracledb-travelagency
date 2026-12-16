-- =============================================================================
-- 10_continuite.sql : prouve que SERVICE_PDB n'a jamais été interrompue.
--
-- Prend les opérations du DERNIER lancement du script 09 et calcule le plus
-- grand écart entre deux opérations consécutives, avec la fonction analytique
-- LAG (= "la valeur de la ligne précédente").
-- La boucle tourne environ toutes les secondes : un écart max de quelques secondes
-- veut dire AUCUNE interruption pendant la panne de AGENCE_PDB.
--
-- Lancer : sqlplus / as sysdba @/scripts/10_continuite.sql
-- =============================================================================
SET LINESIZE 120 FEEDBACK OFF
ALTER SESSION SET CONTAINER = service_pdb;
COLUMN debut   FORMAT A9
COLUMN fin     FORMAT A9
COLUMN verdict FORMAT A35

WITH ops AS (
  SELECT horodatage,
         -- différence de deux DATE = nombre de jours ; x 86 400 = secondes
         (horodatage - LAG(horodatage) OVER (ORDER BY id_operation)) * 86400 AS ecart_s
  FROM   compta.operations
  WHERE  lancement = (SELECT MAX(lancement) FROM compta.operations)
)
SELECT COUNT(*)                          AS operations,
       TO_CHAR(MIN(horodatage), 'HH24:MI:SS') AS debut,
       TO_CHAR(MAX(horodatage), 'HH24:MI:SS') AS fin,
       MAX(ecart_s)                      AS ecart_max_s,
       CASE WHEN MAX(ecart_s) <= 10 THEN 'OK : aucune interruption'
            ELSE 'INTERRUPTION détectée' END AS verdict
FROM   ops;

EXIT
