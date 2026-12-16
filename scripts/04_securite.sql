-- =============================================================================
-- 04_securite.sql : 3 profils, 3 rôles, 3 comptes dans AGENCE_PDB.
--
--   Compte          Profil        Rôle                 Quota sur TS_AGENCE
--   AGENCE_ADMIN    PROF_ADMIN    ROLE_AGENCE_ADMIN    illimité
--   AGENCE_DEV      PROF_DEV      ROLE_AGENCE_DEV      20 Mo
--   AGENCE_LECTEUR  PROF_LECTURE  ROLE_AGENCE_LECTURE  aucun
--
-- PROFIL = règles de mot de passe + limites de ressources.
-- RÔLE   = paquet de privilèges. On donne les privilèges aux rôles, puis un
--          rôle à chaque personne (jamais de privilège donné directement).
-- QUOTA  = espace qu'un compte peut occuper dans un tablespace.
--
-- Prérequis : 02 et 03 (les tables doivent exister pour les GRANT).
-- Lancer    : sqlplus / as sysdba @/scripts/04_securite.sql
-- Relançable : tout est supprimé puis recréé (les DROP échouent au 1er lancement : normal).
-- Mots de passe : valeurs de DÉMONSTRATION, écrites ici exprès.
-- =============================================================================
ALTER SESSION SET CONTAINER = agence_pdb;

-- Nettoyage (pour pouvoir relancer le script)
DROP USER agence_admin CASCADE;
DROP USER agence_dev CASCADE;
DROP USER agence_lecteur CASCADE;
DROP ROLE role_agence_admin;
DROP ROLE role_agence_dev;
DROP ROLE role_agence_lecture;
DROP PROFILE prof_admin CASCADE;
DROP PROFILE prof_dev CASCADE;
DROP PROFILE prof_lecture CASCADE;

WHENEVER SQLERROR EXIT SQL.SQLCODE

-- ----------------------------------------------------------------- 1. PROFILS
-- Attention SQL*Plus : jamais de commentaire "--" APRÈS le ";" sur la même
-- ligne, sinon le ";" n'est pas vu comme la fin de l'ordre.
CREATE PROFILE prof_admin LIMIT
  FAILED_LOGIN_ATTEMPTS    3            -- 3 mauvais mots de passe => compte verrouillé
  PASSWORD_LOCK_TIME       1/24         -- ... pendant 1 heure (1/24 de jour)
  PASSWORD_LIFE_TIME       60           -- mot de passe valable 60 jours
  PASSWORD_REUSE_MAX       5            -- interdit de reprendre un des 5 derniers mots de passe
  PASSWORD_REUSE_TIME      365
  PASSWORD_VERIFY_FUNCTION ora12c_strong_verify_function  -- 9 car. min, 2 maj, 2 min, 2 chiffres, 2 spéciaux
  SESSIONS_PER_USER        3            -- 3 connexions simultanées au plus
  IDLE_TIME                60           -- déconnecté après 60 min d'inactivité
;

CREATE PROFILE prof_dev LIMIT
  FAILED_LOGIN_ATTEMPTS    5
  PASSWORD_LOCK_TIME       1/24
  PASSWORD_LIFE_TIME       90
  PASSWORD_VERIFY_FUNCTION ora12c_verify_function          -- 8 car. min, au moins 1 lettre et 1 chiffre
  SESSIONS_PER_USER        2
  IDLE_TIME                30;

CREATE PROFILE prof_lecture LIMIT
  FAILED_LOGIN_ATTEMPTS    5
  PASSWORD_LIFE_TIME       180
  PASSWORD_VERIFY_FUNCTION ora12c_verify_function
  SESSIONS_PER_USER        1            -- une seule connexion à la fois
  IDLE_TIME                15
  CONNECT_TIME             240          -- session coupée au bout de 4 heures
;

-- ----------------------------------------------------------------- 2. RÔLES
-- Rôles emboîtés : LECTURE ⊂ DEV ⊂ ADMIN (chaque rôle reçoit le précédent).
CREATE ROLE role_agence_lecture;
CREATE ROLE role_agence_dev;
CREATE ROLE role_agence_admin;

-- Lecture seule : se connecter + lire les tables de l'agence
GRANT CREATE SESSION TO role_agence_lecture;
GRANT SELECT ON agence_app.destinations       TO role_agence_lecture;
GRANT SELECT ON agence_app.clients            TO role_agence_lecture;
GRANT SELECT ON agence_app.voyages            TO role_agence_lecture;
GRANT SELECT ON agence_app.reservations       TO role_agence_lecture;
GRANT SELECT ON agence_app.reservations_audit TO role_agence_lecture;

-- Développeur : tout ce que fait le lecteur + modifier les données métier
-- + créer ses propres objets. PAS le journal d'audit (rempli par trigger seulement).
GRANT role_agence_lecture TO role_agence_dev;
GRANT INSERT, UPDATE, DELETE ON agence_app.destinations TO role_agence_dev;
GRANT INSERT, UPDATE, DELETE ON agence_app.clients      TO role_agence_dev;
GRANT INSERT, UPDATE, DELETE ON agence_app.voyages      TO role_agence_dev;
GRANT INSERT, UPDATE, DELETE ON agence_app.reservations TO role_agence_dev;
GRANT CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO role_agence_dev;
-- (EXECUTE sur le package PKG_AGENCE est donné dans le script 06, après sa création)

-- Administrateur : tout ce que fait le dev + gérer les comptes de la PDB
GRANT role_agence_dev TO role_agence_admin;
GRANT CREATE USER, ALTER USER, DROP USER, CREATE ROLE,
      CREATE PROFILE, ALTER PROFILE,
      SELECT ANY DICTIONARY            -- lire V$DATAFILE, DBA_USERS... (surveillance)
  TO role_agence_admin;

-- ----------------------------------------------------------------- 3. COMPTES
-- Le profil est donné dès le CREATE : le mot de passe est donc vérifié par
-- la fonction de complexité (un mot de passe trop faible => ORA-28003).
CREATE USER agence_admin IDENTIFIED BY "Admin#Agence_2026"
  PROFILE prof_admin DEFAULT TABLESPACE ts_agence QUOTA UNLIMITED ON ts_agence;
CREATE USER agence_dev IDENTIFIED BY "Dev_Agence2026"
  PROFILE prof_dev DEFAULT TABLESPACE ts_agence QUOTA 20M ON ts_agence;
-- Lecteur : pas de quota, il ne peut rien stocker
CREATE USER agence_lecteur IDENTIFIED BY "Lecteur_2026"
  PROFILE prof_lecture DEFAULT TABLESPACE ts_agence;

GRANT role_agence_admin   TO agence_admin;
GRANT role_agence_dev     TO agence_dev;
GRANT role_agence_lecture TO agence_lecteur;
-- L'admin peut donner les rôles DEV et LECTURE à de nouveaux comptes
GRANT role_agence_dev, role_agence_lecture TO agence_admin WITH ADMIN OPTION;

-- ----------------------------------------------------------------- Récapitulatif
SET LINESIZE 150 PAGESIZE 50 FEEDBACK OFF
COLUMN username       FORMAT A15
COLUMN profile        FORMAT A13
COLUMN account_status FORMAT A10
COLUMN granted_role   FORMAT A20
COLUMN quota          FORMAT A10
PROMPT === Comptes, profils, rôles et quotas ===
SELECT u.username, u.profile, u.account_status, r.granted_role,
       CASE WHEN q.max_bytes IS NULL THEN 'aucun'
            WHEN q.max_bytes = -1    THEN 'illimité'
            ELSE q.max_bytes/1024/1024 || ' Mo' END AS quota
FROM   dba_users u
JOIN   dba_role_privs r ON r.grantee = u.username AND r.admin_option = 'NO'
LEFT JOIN dba_ts_quotas q ON q.username = u.username AND q.tablespace_name = 'TS_AGENCE'
WHERE  u.username IN ('AGENCE_ADMIN', 'AGENCE_DEV', 'AGENCE_LECTEUR')
ORDER  BY u.username;

EXIT
