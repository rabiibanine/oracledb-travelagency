-- =============================================================================
-- 05_tests_securite.sql : prouve que les règles du script 04 fonctionnent.
--
-- On se connecte successivement avec chaque compte et on essaie des actions.
-- Avant chaque essai, un PROMPT dit ce qu'on attend : une erreur ORA-xxxxx
-- attendue veut dire que la SÉCURITÉ FONCTIONNE.
--
-- Lancer   : sqlplus / as sysdba @/scripts/05_tests_securite.sql
-- Effet    : aucun (les objets et comptes de test sont supprimés).
-- =============================================================================
SET FEEDBACK ON
-- On veut voir toutes les erreurs, pas s'arrêter à la première
WHENEVER SQLERROR CONTINUE

PROMPT
PROMPT ========== 1. Compte LECTURE SEULE (AGENCE_LECTEUR) ==========
CONNECT agence_lecteur/"Lecteur_2026"@localhost:1521/agence_pdb
PROMPT >> Lire : autorisé
SELECT COUNT(*) AS nb_reservations FROM agence_app.reservations;
PROMPT >> Écrire : attendu ORA-01031 (privilèges insuffisants)
DELETE FROM agence_app.clients;
PROMPT >> Créer une table : attendu ORA-01031
CREATE TABLE essai (x NUMBER);

PROMPT
PROMPT ========== 2. Compte DÉVELOPPEUR (AGENCE_DEV) ==========
CONNECT agence_dev/"Dev_Agence2026"@localhost:1521/agence_pdb
PROMPT >> Modifier une donnée métier : autorisé (puis annulé)
UPDATE agence_app.voyages SET prix = prix WHERE id_voyage = 1;
ROLLBACK;
PROMPT >> Effacer le journal d'audit : attendu ORA-01031
DELETE FROM agence_app.reservations_audit;
PROMPT >> Créer un utilisateur : attendu ORA-01031 (réservé à l'admin)
CREATE USER pirate IDENTIFIED BY "Pirate_2026";
PROMPT >> Créer une table dans son schéma : autorisé
CREATE TABLE test_quota (donnees CHAR(2000));
PROMPT >> Remplir 30 Mo alors que le quota est de 20 Mo : attendu ORA-01536 (quota dépassé)
BEGIN
  FOR i IN 1 .. 15000 LOOP            -- 15 000 lignes x 2 000 octets = 30 Mo
    INSERT INTO test_quota VALUES ('x');
  END LOOP;
  COMMIT;
END;
/
DROP TABLE test_quota PURGE;

PROMPT
PROMPT ========== 3. Compte ADMINISTRATEUR (AGENCE_ADMIN) ==========
CONNECT agence_admin/"Admin#Agence_2026"@localhost:1521/agence_pdb
PROMPT >> Lire le dictionnaire (V$DATAFILE) : autorisé
SELECT COUNT(*) AS nb_fichiers FROM v$datafile;
PROMPT >> Créer un compte, lui donner un rôle, le supprimer : autorisé
CREATE USER temp_test IDENTIFIED BY "Nouveau_2026" PROFILE prof_lecture;
GRANT role_agence_lecture TO temp_test;
DROP USER temp_test;

PROMPT
PROMPT ========== 4. PROFILS DE MOTS DE PASSE (en SYSDBA) ==========
CONNECT / AS SYSDBA
ALTER SESSION SET CONTAINER = agence_pdb;
PROMPT >> Mot de passe trop faible : attendu ORA-28003 (fonction de complexité)
CREATE USER test_faible IDENTIFIED BY "abc" PROFILE prof_dev;

PROMPT >> Verrouillage : compte jetable avec PROF_ADMIN (3 essais maximum)
CREATE USER test_verrou IDENTIFIED BY "Verrou#Test_99" PROFILE prof_admin;
GRANT CREATE SESSION TO test_verrou;
PROMPT >> 3 mauvais mots de passe : attendu ORA-01017 trois fois
CONNECT test_verrou/"Mauvais_1"@localhost:1521/agence_pdb
CONNECT test_verrou/"Mauvais_2"@localhost:1521/agence_pdb
CONNECT test_verrou/"Mauvais_3"@localhost:1521/agence_pdb
PROMPT >> 4e essai avec le BON mot de passe : attendu ORA-28000 (compte verrouillé)
CONNECT test_verrou/"Verrou#Test_99"@localhost:1521/agence_pdb

CONNECT / AS SYSDBA
ALTER SESSION SET CONTAINER = agence_pdb;
DROP USER test_verrou;
COLUMN username FORMAT A16
COLUMN account_status FORMAT A16
PROMPT >> Les vrais comptes n'ont jamais été verrouillés :
SELECT username, account_status FROM dba_users WHERE username LIKE 'AGENCE%' ORDER BY 1;

PROMPT
PROMPT Limite de sessions (PROF_LECTURE : 1 session) : à tester à la main avec
PROMPT deux terminaux connectés en AGENCE_LECTEUR (le 2e reçoit ORA-02391).
EXIT
