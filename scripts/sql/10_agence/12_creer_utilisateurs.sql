-- =============================================================================
-- 12_creer_utilisateurs.sql : les 3 comptes nominatifs de AGENCE_PDB (phase 2).
--
--   Compte          Profil        Rôle                  Quota TS_AGENCE
--   AGENCE_ADMIN    PROF_ADMIN    ROLE_AGENCE_ADMIN     illimité
--   AGENCE_DEV      PROF_DEV      ROLE_AGENCE_DEV       20 Mo
--   AGENCE_LECTEUR  PROF_LECTURE  ROLE_AGENCE_LECTURE   aucun (0)
--
-- Le mot de passe est contrôlé par la fonction de complexité du profil :
-- un mot de passe trop faible fait échouer la création (ORA-28003).
--
-- Usage    : sqlplus / as sysdba @12_creer_utilisateurs.sql <mdp_admin> <mdp_dev> <mdp_lecteur>
-- Résultat : 3 comptes ouverts. Ré-exécutable : un compte existant est mis à
--            jour (profil, quota) et déverrouillé ; son mot de passe est conservé.
-- =============================================================================
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

ALTER SESSION SET CONTAINER = AGENCE_PDB;
-- Le tampon DBMS_OUTPUT est propre à chaque conteneur : à réactiver après le changement
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  PROCEDURE definir_utilisateur(p_nom VARCHAR2, p_mdp VARCHAR2, p_profil VARCHAR2,
                                p_role VARCHAR2, p_quota VARCHAR2) IS
    v_nb NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM dba_users WHERE username = p_nom;
    -- Le profil est indiqué dès le CREATE : la fonction de complexité s'applique
    -- donc au premier mot de passe.
    -- Pour un compte existant, on ne redonne pas le mot de passe : les profils
    -- interdisent de réutiliser un ancien mot de passe (ORA-28007).
    EXECUTE IMMEDIATE CASE WHEN v_nb = 0 THEN 'CREATE' ELSE 'ALTER' END
      || ' USER ' || p_nom
      || CASE WHEN v_nb = 0 THEN ' IDENTIFIED BY "' || p_mdp || '"' END
      || ' PROFILE ' || p_profil
      || ' DEFAULT TABLESPACE ts_agence TEMPORARY TABLESPACE temp'
      || ' QUOTA ' || p_quota || ' ON ts_agence'
      || ' ACCOUNT UNLOCK';
    EXECUTE IMMEDIATE 'GRANT ' || p_role || ' TO ' || p_nom;
    DBMS_OUTPUT.PUT_LINE('Utilisateur ' || p_nom || CASE WHEN v_nb = 0 THEN ' créé.' ELSE ' mis à jour.' END);
  END;
BEGIN
  definir_utilisateur('AGENCE_ADMIN',   '&1', 'PROF_ADMIN',   'ROLE_AGENCE_ADMIN',   'UNLIMITED');
  definir_utilisateur('AGENCE_DEV',     '&2', 'PROF_DEV',     'ROLE_AGENCE_DEV',     '20M');
  definir_utilisateur('AGENCE_LECTEUR', '&3', 'PROF_LECTURE', 'ROLE_AGENCE_LECTURE', '0');
END;
/

-- L'administrateur peut attribuer les rôles applicatifs à de nouveaux comptes
GRANT role_agence_dev, role_agence_lecture TO agence_admin WITH ADMIN OPTION;

-- Récapitulatif (utile pour le rapport)
SET LINESIZE 160 PAGESIZE 50
COLUMN username       FORMAT A15
COLUMN profile        FORMAT A13
COLUMN account_status FORMAT A15
COLUMN granted_role   FORMAT A20
COLUMN quota          FORMAT A10
PROMPT === Comptes, profils et quotas ===
SELECT u.username, u.profile, u.account_status, r.granted_role,
       CASE WHEN q.max_bytes IS NULL OR q.max_bytes = 0 THEN 'aucun'
            WHEN q.max_bytes = -1 THEN 'ILLIMITÉ'
            ELSE ROUND(q.max_bytes / 1024 / 1024) || ' Mo' END AS quota
FROM   dba_users u
JOIN   dba_role_privs r ON r.grantee = u.username AND r.granted_role LIKE 'ROLE_AGENCE%'
                       AND r.admin_option = 'NO'
LEFT JOIN dba_ts_quotas q ON q.username = u.username AND q.tablespace_name = 'TS_AGENCE'
WHERE  u.username LIKE 'AGENCE\_%' ESCAPE '\'
ORDER  BY u.username;

EXIT
