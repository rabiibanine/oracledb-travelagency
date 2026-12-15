-- =============================================================================
-- 02_verifier_continuite.sql : prouve que SERVICE_PDB n'a jamais été interrompue.
--
-- Analyse la table HEARTBEAT sur les &1 dernières secondes : nombre de
-- battements, premier/dernier, et plus grand écart entre deux battements
-- consécutifs (fonction analytique LAG). Un écart maximal de quelques
-- secondes = aucune interruption pendant la panne de AGENCE_PDB.
--
-- Usage : sqlplus / as sysdba @02_verifier_continuite.sql <secondes>
-- =============================================================================
SET LINESIZE 160 PAGESIZE 50 VERIFY OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER = SERVICE_PDB;

COLUMN premier      FORMAT A20
COLUMN dernier      FORMAT A20
COLUMN ecart_max_s  FORMAT 990.0
COLUMN verdict      FORMAT A45
PROMPT === Continuité de SERVICE_PDB (HEARTBEAT) ===
WITH b AS (
  SELECT horodatage,
         horodatage - LAG(horodatage) OVER (ORDER BY horodatage) AS ecart
  FROM   service_app.heartbeat
  WHERE  horodatage > SYSTIMESTAMP - NUMTODSINTERVAL(&1, 'SECOND')
)
SELECT COUNT(*)                                       AS battements,
       TO_CHAR(MIN(horodatage), 'DD/MM HH24:MI:SS')   AS premier,
       TO_CHAR(MAX(horodatage), 'DD/MM HH24:MI:SS')   AS dernier,
       MAX(EXTRACT(SECOND FROM ecart) + 60 * EXTRACT(MINUTE FROM ecart)
           + 3600 * EXTRACT(HOUR FROM ecart))         AS ecart_max_s,
       CASE WHEN COUNT(*) = 0 THEN 'AUCUN BATTEMENT'
            WHEN MAX(EXTRACT(SECOND FROM ecart) + 60 * EXTRACT(MINUTE FROM ecart)
                     + 3600 * EXTRACT(HOUR FROM ecart)) <= 10
            THEN 'OK : aucune interruption (écart <= 10 s)'
            ELSE 'INTERRUPTION détectée' END             AS verdict
FROM b;
EXIT
