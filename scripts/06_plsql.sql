-- =============================================================================
-- 06_plsql.sql : automatisation PL/SQL de l'agence (fonction, procédures,
--                curseurs, triggers, tâche planifiée).
--
--   Package PKG_AGENCE
--     f_prix_total            FONCTION  : prix d'une réservation, avec remises
--     p_creer_reservation     PROCÉDURE : réserve des places
--     p_annuler_reservation   PROCÉDURE : annule une réservation
--     p_expirer_reservations  PROCÉDURE + CURSEUR EXPLICITE (FOR UPDATE) :
--                             annule les réservations en attente dont le départ est proche
--     p_rapport_destinations  PROCÉDURE + CURSEUR (boucle FOR) : chiffre d'affaires par destination
--   Triggers sur RESERVATIONS
--     trg_resa_controle  refuse un voyage déjà parti ou sans assez de places
--     trg_resa_places    met à jour VOYAGES.places_restantes
--     trg_resa_audit     écrit chaque modification dans RESERVATIONS_AUDIT
--   Tâche planifiée
--     JOB_EXPIRER_RESERVATIONS : appelle p_expirer_reservations chaque nuit à 2 h
--
-- Prérequis : 02, 03, 04.
-- Lancer    : sqlplus / as sysdba @/scripts/06_plsql.sql
-- Résultat  : "No errors." après chaque objet, 3 triggers ENABLED, 1 job.
-- =============================================================================
ALTER SESSION SET CONTAINER = agence_pdb;
ALTER SESSION SET CURRENT_SCHEMA = agence_app;

-- ============================================================ PACKAGE : spécification
-- La spécification = ce qui est visible de l'extérieur (comme un fichier .h)
CREATE OR REPLACE PACKAGE pkg_agence AS
  FUNCTION  f_prix_total(p_id_voyage NUMBER, p_nb_places NUMBER, p_id_client NUMBER) RETURN NUMBER;
  PROCEDURE p_creer_reservation(p_id_client NUMBER, p_id_voyage NUMBER, p_nb_places NUMBER,
                                p_id_reservation OUT NUMBER);
  PROCEDURE p_annuler_reservation(p_id_reservation NUMBER);
  PROCEDURE p_expirer_reservations(p_nb_annulees OUT NUMBER);
  PROCEDURE p_rapport_destinations;
END pkg_agence;
/
SHOW ERRORS

-- ============================================================ PACKAGE : corps
CREATE OR REPLACE PACKAGE BODY pkg_agence AS

  -- Prix = prix par personne x places, avec remises :
  --   -5 % à partir de 3 places, -10 % si le client a déjà 3 réservations confirmées.
  FUNCTION f_prix_total(p_id_voyage NUMBER, p_nb_places NUMBER, p_id_client NUMBER) RETURN NUMBER IS
    v_prix   voyages.prix%TYPE;           -- %TYPE : même type que la colonne
    v_fidele NUMBER;
    v_remise NUMBER := 0;
  BEGIN
    SELECT prix INTO v_prix FROM voyages WHERE id_voyage = p_id_voyage;
    SELECT COUNT(*) INTO v_fidele FROM reservations
    WHERE  id_client = p_id_client AND statut = 'CONFIRMEE';

    IF p_nb_places >= 3 THEN v_remise := v_remise + 0.05; END IF;
    IF v_fidele    >= 3 THEN v_remise := v_remise + 0.10; END IF;
    RETURN ROUND(v_prix * p_nb_places * (1 - v_remise), 2);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'Voyage ' || p_id_voyage || ' inconnu');
  END f_prix_total;

  -- Crée une réservation EN_ATTENTE. Les contrôles (départ, places) et la mise
  -- à jour des places sont faits par les triggers : ils s'appliquent donc aussi
  -- à quelqu'un qui ferait un INSERT direct sans passer par cette procédure.
  PROCEDURE p_creer_reservation(p_id_client NUMBER, p_id_voyage NUMBER, p_nb_places NUMBER,
                                p_id_reservation OUT NUMBER) IS
    v_places NUMBER;
  BEGIN
    -- FOR UPDATE verrouille la ligne du voyage jusqu'au COMMIT : deux clients qui
    -- réservent en même temps passent l'un après l'autre (pas de surréservation).
    SELECT places_restantes INTO v_places FROM voyages
    WHERE  id_voyage = p_id_voyage FOR UPDATE;

    INSERT INTO reservations (id_client, id_voyage, nb_places, montant, statut)
    VALUES (p_id_client, p_id_voyage, p_nb_places,
            f_prix_total(p_id_voyage, p_nb_places, p_id_client), 'EN_ATTENTE')
    RETURNING id_reservation INTO p_id_reservation;   -- renvoie le numéro créé
  END p_creer_reservation;

  PROCEDURE p_annuler_reservation(p_id_reservation NUMBER) IS
  BEGIN
    -- Le trigger trg_resa_places rend les places au voyage
    UPDATE reservations SET statut = 'ANNULEE'
    WHERE  id_reservation = p_id_reservation AND statut <> 'ANNULEE';
    IF SQL%ROWCOUNT = 0 THEN        -- SQL%ROWCOUNT : nb de lignes touchées par le dernier ordre
      RAISE_APPLICATION_ERROR(-20030, 'Réservation ' || p_id_reservation || ' inconnue ou déjà annulée');
    END IF;
  END p_annuler_reservation;

  -- CURSEUR EXPLICITE : déclaré, ouvert, lu ligne par ligne, fermé.
  -- FOR UPDATE verrouille les lignes lues ; WHERE CURRENT OF modifie la ligne courante.
  PROCEDURE p_expirer_reservations(p_nb_annulees OUT NUMBER) IS
    CURSOR c_a_expirer IS
      SELECT r.id_reservation
      FROM   reservations r JOIN voyages v ON v.id_voyage = r.id_voyage
      WHERE  r.statut = 'EN_ATTENTE'
      AND    v.date_depart <= TRUNC(SYSDATE) + 7        -- départ dans 7 jours ou moins
      FOR UPDATE OF r.statut;
    v_id reservations.id_reservation%TYPE;
  BEGIN
    p_nb_annulees := 0;
    OPEN c_a_expirer;
    LOOP
      FETCH c_a_expirer INTO v_id;
      EXIT WHEN c_a_expirer%NOTFOUND;
      UPDATE reservations SET statut = 'ANNULEE' WHERE CURRENT OF c_a_expirer;
      p_nb_annulees := p_nb_annulees + 1;
    END LOOP;
    CLOSE c_a_expirer;
  END p_expirer_reservations;

  -- CURSEUR en boucle FOR : Oracle ouvre, lit et ferme le curseur tout seul.
  PROCEDURE p_rapport_destinations IS
  BEGIN
    FOR ligne IN (SELECT d.ville, COUNT(*) AS nb, SUM(r.montant) AS ca
                  FROM   reservations r
                  JOIN   voyages v      ON v.id_voyage = r.id_voyage
                  JOIN   destinations d ON d.id_destination = v.id_destination
                  WHERE  r.statut = 'CONFIRMEE'
                  GROUP  BY d.ville
                  ORDER  BY ca DESC
                  FETCH FIRST 5 ROWS ONLY) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(ligne.ville, 12) || LPAD(ligne.nb, 5) || ' réservations  '
                           || TO_CHAR(ligne.ca, '999G999G990') || ' MAD');
    END LOOP;
  END p_rapport_destinations;

END pkg_agence;
/
SHOW ERRORS

-- ============================================================ TRIGGERS
-- BEFORE INSERT, pour chaque ligne : contrôles avant l'écriture.
-- :NEW = la ligne qui va être insérée.
CREATE OR REPLACE TRIGGER trg_resa_controle
BEFORE INSERT ON reservations
FOR EACH ROW
DECLARE
  v_depart voyages.date_depart%TYPE;
  v_places voyages.places_restantes%TYPE;
BEGIN
  SELECT date_depart, places_restantes INTO v_depart, v_places
  FROM   voyages WHERE id_voyage = :NEW.id_voyage;

  IF v_depart < TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20010, 'Le voyage ' || :NEW.id_voyage || ' est déjà parti');
  END IF;
  IF :NEW.nb_places > v_places THEN
    RAISE_APPLICATION_ERROR(-20011, 'Places insuffisantes : ' || v_places || ' disponible(s)');
  END IF;
END;
/
SHOW ERRORS

-- AFTER INSERT OR UPDATE : places_restantes du voyage suit les réservations.
-- :OLD = la ligne avant modification (vide pour un INSERT).
CREATE OR REPLACE TRIGGER trg_resa_places
AFTER INSERT OR UPDATE OF statut ON reservations
FOR EACH ROW
BEGIN
  IF INSERTING AND :NEW.statut <> 'ANNULEE' THEN
    UPDATE voyages SET places_restantes = places_restantes - :NEW.nb_places
    WHERE  id_voyage = :NEW.id_voyage;
  ELSIF UPDATING AND :OLD.statut <> 'ANNULEE' AND :NEW.statut = 'ANNULEE' THEN
    UPDATE voyages SET places_restantes = places_restantes + :NEW.nb_places   -- places rendues
    WHERE  id_voyage = :NEW.id_voyage;
  END IF;
END;
/
SHOW ERRORS

-- Audit : qui a fait quoi, quand.
CREATE OR REPLACE TRIGGER trg_resa_audit
AFTER INSERT OR UPDATE OR DELETE ON reservations
FOR EACH ROW
DECLARE
  v_operation VARCHAR2(6);
BEGIN
  v_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  INSERT INTO reservations_audit (id_reservation, operation, ancien_statut, nouveau_statut, utilisateur)
  VALUES (NVL(:NEW.id_reservation, :OLD.id_reservation), v_operation, :OLD.statut, :NEW.statut,
          SYS_CONTEXT('USERENV', 'SESSION_USER'));   -- le vrai compte connecté (ex. AGENCE_DEV)
END;
/
SHOW ERRORS

-- ============================================================ TÂCHE PLANIFIÉE
-- (Au premier lancement, DROP_JOB échoue avec ORA-27475 : normal.)
EXEC DBMS_SCHEDULER.DROP_JOB('AGENCE_APP.JOB_EXPIRER_RESERVATIONS')
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'AGENCE_APP.JOB_EXPIRER_RESERVATIONS',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'DECLARE n NUMBER; BEGIN agence_app.pkg_agence.p_expirer_reservations(n); COMMIT; END;',
    repeat_interval => 'FREQ=DAILY;BYHOUR=2;BYMINUTE=0',     -- tous les jours à 2 h
    enabled         => TRUE);
END;
/

-- ============================================================ DROITS
-- Les développeurs (et donc l'admin) peuvent utiliser le package.
GRANT EXECUTE ON agence_app.pkg_agence TO role_agence_dev;

-- ============================================================ Vérification
SET LINESIZE 150 FEEDBACK OFF
COLUMN object_name FORMAT A25
COLUMN object_type FORMAT A13
COLUMN job_name    FORMAT A26
COLUMN next_run    FORMAT A17
PROMPT === Objets PL/SQL de AGENCE_APP ===
SELECT object_name, object_type, status FROM dba_objects
WHERE  owner = 'AGENCE_APP' AND object_type IN ('PACKAGE', 'PACKAGE BODY', 'TRIGGER')
ORDER  BY object_type, object_name;
SELECT job_name, enabled, TO_CHAR(next_run_date, 'DD/MM/YYYY HH24:MI') AS next_run
FROM   dba_scheduler_jobs WHERE owner = 'AGENCE_APP';

EXIT
