-- =============================================================================
-- 11_verifier.sql : "photo" de l'état de la base, à lancer AVANT une panne et
-- APRÈS une restauration, pour comparer les deux.
--
--   1. état des PDB (READ WRITE = ouverte, MOUNTED = fermée)
--   2. V$RECOVER_FILE : fichiers qui ont besoin d'une récupération (doit être vide)
--   3. nombre de lignes de chaque table de AGENCE_APP
--   4. les clients MARQUEUR, insérés APRÈS la sauvegarde par les scripts de panne :
--        - toujours là après la restauration => restauration COMPLÈTE (rien perdu)
--        - disparus                          => les modifications après la sauvegarde sont perdues
--
-- Lancer : sqlplus / as sysdba @/scripts/11_verifier.sql
-- (Si AGENCE_PDB est en panne, les parties 3 et 4 affichent une erreur : normal.)
-- =============================================================================
SET LINESIZE 120 PAGESIZE 50 FEEDBACK ON
WHENEVER SQLERROR CONTINUE
COLUMN pdb       FORMAT A12
COLUMN open_mode FORMAT A10
COLUMN error     FORMAT A20
COLUMN heure     FORMAT A10

PROMPT === 1. État des PDB ===
SELECT name AS pdb, open_mode FROM v$pdbs ORDER BY con_id;

PROMPT === 2. Fichiers à récupérer (V$RECOVER_FILE) ===
SELECT file#, error FROM v$recover_file;

ALTER SESSION SET CONTAINER = agence_pdb;
PROMPT === 3. Contenu de AGENCE_APP ===
SELECT (SELECT COUNT(*) FROM agence_app.clients)            AS clients,
       (SELECT COUNT(*) FROM agence_app.voyages)            AS voyages,
       (SELECT COUNT(*) FROM agence_app.reservations)       AS reservations,
       (SELECT COUNT(*) FROM agence_app.reservations_audit) AS lignes_audit
FROM dual;

PROMPT === 4. Marqueurs (clients insérés après la sauvegarde) ===
SELECT id_client, prenom AS heure FROM agence_app.clients WHERE nom = 'MARQUEUR' ORDER BY id_client;

EXIT
