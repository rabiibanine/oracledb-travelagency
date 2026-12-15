-- =============================================================================
-- 01_creer_pdbs.sql : création des deux PDB du projet (à exécuter dans CDB$ROOT).
--
--   AGENCE_PDB  : base de l'agence de voyages (clients, voyages, réservations).
--                 C'est la PDB dont on simulera la perte des fichiers.
--   SERVICE_PDB : base du service Comptabilité, qui doit rester active
--                 pendant la panne de AGENCE_PDB.
--
-- Usage    : sqlplus / as sysdba @01_creer_pdbs.sql <mot_de_passe_admin_pdb>
-- Résultat : les deux PDB sont créées, ouvertes et leur état est sauvegardé
--            (réouverture automatique au redémarrage de la CDB).
-- Ré-exécutable : une PDB déjà existante est ignorée.
-- =============================================================================
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

DEFINE pdb_admin_pwd = &1

DECLARE
  -- Crée une PDB à partir de PDB$SEED si elle n'existe pas encore.
  -- FILE_NAME_CONVERT place ses fichiers dans un dossier dédié, ce qui permet
  -- d'identifier (et de supprimer pendant la démo) uniquement ses fichiers.
  PROCEDURE creer_pdb(p_nom VARCHAR2, p_admin VARCHAR2) IS
    v_nb NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_nb FROM cdb_pdbs WHERE pdb_name = p_nom;
    IF v_nb > 0 THEN
      DBMS_OUTPUT.PUT_LINE('PDB ' || p_nom || ' déjà présente : ignorée.');
      RETURN;
    END IF;
    EXECUTE IMMEDIATE
      'CREATE PLUGGABLE DATABASE ' || p_nom ||
      ' ADMIN USER ' || p_admin || ' IDENTIFIED BY "&pdb_admin_pwd"' ||
      ' FILE_NAME_CONVERT = (''/opt/oracle/oradata/XE/pdbseed/'',' ||
      ' ''/opt/oracle/oradata/XE/' || p_nom || '/'')';
    EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE ' || p_nom || ' OPEN';
    -- SAVE STATE : la PDB sera rouverte automatiquement au prochain STARTUP
    EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE ' || p_nom || ' SAVE STATE';
    DBMS_OUTPUT.PUT_LINE('PDB ' || p_nom || ' créée et ouverte.');
  END;
BEGIN
  creer_pdb('AGENCE_PDB',  'AGENCE_PDBADMIN');
  creer_pdb('SERVICE_PDB', 'SERVICE_PDBADMIN');
END;
/

EXIT
