-- =============================================================================
-- 22_creer_job.sql : tâche planifiée DBMS_SCHEDULER (phase 3).
--
-- JOB_EXPIRER_RESERVATIONS : chaque nuit à 2 h, annule les réservations en
-- attente et impayées dont le voyage part dans moins de 7 jours, puis
-- recalcule le rapport du mois en cours.
--
-- Usage    : sqlplus / as sysdba @22_creer_job.sql
-- Résultat : job AGENCE_APP.JOB_EXPIRER_RESERVATIONS activé. Ré-exécutable.
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED

BEGIN
  -- Suppression de l'ancienne version du job si elle existe
  BEGIN
    DBMS_SCHEDULER.DROP_JOB('AGENCE_APP.JOB_EXPIRER_RESERVATIONS', force => TRUE);
  EXCEPTION WHEN OTHERS THEN NULL;   -- ORA-27475 : job inexistant
  END;

  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'AGENCE_APP.JOB_EXPIRER_RESERVATIONS',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'DECLARE n NUMBER;
                        BEGIN
                          agence_app.pkg_agence.p_expirer_reservations(7, n);
                          agence_app.pkg_agence.p_rapport_mensuel(SYSDATE);
                          COMMIT;
                        END;',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY;BYHOUR=2;BYMINUTE=0;BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Annule les réservations impayées à moins de 7 jours du départ');
  DBMS_OUTPUT.PUT_LINE('Job AGENCE_APP.JOB_EXPIRER_RESERVATIONS créé.');
END;
/

COLUMN job_name        FORMAT A28
COLUMN repeat_interval FORMAT A45
COLUMN next_run        FORMAT A20
SELECT job_name, enabled, repeat_interval,
       TO_CHAR(next_run_date, 'DD/MM/YYYY HH24:MI') AS next_run
FROM   dba_scheduler_jobs WHERE owner = 'AGENCE_APP';

EXIT
