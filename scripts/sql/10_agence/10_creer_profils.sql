-- =============================================================================
-- 10_creer_profils.sql : profils de mots de passe et de ressources (phase 2).
--
-- Un profil regroupe :
--   - des règles de mot de passe (tentatives avant verrouillage, durée de vie,
--     réutilisation, fonction de complexité) ;
--   - des limites de ressources (sessions simultanées, inactivité, durée de
--     connexion). Elles ne sont appliquées que si RESOURCE_LIMIT = TRUE
--     (valeur par défaut depuis Oracle 12.2, forcée ici par sécurité).
--
--   PROF_ADMIN    administrateur : règles les plus strictes
--   PROF_DEV      développeur    : règles standard, 2 sessions max
--   PROF_LECTURE  lecture seule  : 1 session, déconnexion rapide si inactif
--
-- Usage    : sqlplus / as sysdba @10_creer_profils.sql
-- Résultat : 3 profils locaux à AGENCE_PDB. Ré-exécutable (CREATE ou ALTER).
-- =============================================================================
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

-- Paramètre d'instance (niveau CDB) : active l'application des limites de ressources
ALTER SYSTEM SET resource_limit = TRUE SCOPE = BOTH;

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  -- Crée le profil s'il n'existe pas, sinon le modifie avec les mêmes limites
  PROCEDURE definir_profil(p_nom VARCHAR2, p_limites VARCHAR2) IS
    v_nb NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM dba_profiles WHERE profile = p_nom AND ROWNUM = 1;
    EXECUTE IMMEDIATE CASE WHEN v_nb = 0 THEN 'CREATE' ELSE 'ALTER' END
                      || ' PROFILE ' || p_nom || ' LIMIT ' || p_limites;
    DBMS_OUTPUT.PUT_LINE('Profil ' || p_nom || CASE WHEN v_nb = 0 THEN ' créé.' ELSE ' mis à jour.' END);
  END;
BEGIN
  definir_profil('PROF_ADMIN',
    ' FAILED_LOGIN_ATTEMPTS    3'           ||  -- verrouillage après 3 échecs
    ' PASSWORD_LOCK_TIME       1/24'        ||  -- ... pendant 1 heure
    ' PASSWORD_LIFE_TIME       60'          ||  -- mot de passe valable 60 jours
    ' PASSWORD_GRACE_TIME      7'           ||  -- 7 jours pour le changer ensuite
    ' PASSWORD_REUSE_TIME      365'         ||  -- pas de réutilisation avant 1 an
    ' PASSWORD_REUSE_MAX       5'           ||  -- ... ni avant 5 changements
    ' PASSWORD_VERIFY_FUNCTION ORA12C_STRONG_VERIFY_FUNCTION' || -- 9 car., 2 maj., 2 min., 2 chiffres, 2 spéciaux
    ' SESSIONS_PER_USER        3'           ||
    ' IDLE_TIME                60');            -- minutes d'inactivité avant déconnexion

  definir_profil('PROF_DEV',
    ' FAILED_LOGIN_ATTEMPTS    5'           ||
    ' PASSWORD_LOCK_TIME       1/24'        ||
    ' PASSWORD_LIFE_TIME       90'          ||
    ' PASSWORD_GRACE_TIME      7'           ||
    ' PASSWORD_REUSE_MAX       3'           ||
    ' PASSWORD_REUSE_TIME      180'         ||
    ' PASSWORD_VERIFY_FUNCTION ORA12C_VERIFY_FUNCTION' ||        -- 8 car., au moins 1 lettre et 1 chiffre
    ' SESSIONS_PER_USER        2'           ||
    ' IDLE_TIME                30');

  definir_profil('PROF_LECTURE',
    ' FAILED_LOGIN_ATTEMPTS    5'           ||
    ' PASSWORD_LOCK_TIME       1/24'        ||
    ' PASSWORD_LIFE_TIME       180'         ||
    ' PASSWORD_VERIFY_FUNCTION ORA12C_VERIFY_FUNCTION' ||
    ' SESSIONS_PER_USER        1'           ||  -- une seule session à la fois
    ' IDLE_TIME                15'          ||
    ' CONNECT_TIME             240');           -- session coupée après 4 heures
END;
/

EXIT
