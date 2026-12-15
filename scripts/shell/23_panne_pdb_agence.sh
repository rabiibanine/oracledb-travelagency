#!/usr/bin/env bash
# =============================================================================
# 23_panne_pdb_agence.sh : PANNE DU SUJET 6. Les fichiers de AGENCE_PDB sont
# perdus alors que la base est ouverte et que SERVICE_PDB travaille.
#
# À lancer pendant que 06_charge_continue.sh tourne dans un autre terminal.
# Étapes : 1. activité APRÈS la sauvegarde : 3 réservations via PKG_AGENCE,
#             un MARQUEUR, bascules de journal (une partie des modifications
#             est dans les archives, une partie dans le redo en ligne)
#          2. photographie "juste avant la panne" = ce que la restauration
#             complète doit retrouver
#          3. suppression des fichiers de données de AGENCE_PDB (base ouverte)
#          4. Linux garde les fichiers supprimés accessibles tant qu'ils sont
#             ouverts : on ferme la PDB (CLOSE ABORT, comme un crash) et la
#             réouverture échoue -> ORA-01157 / ORA-01110
# Usage    : ./scripts/shell/23_panne_pdb_agence.sh
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
echo ">> 1. Activité après la sauvegarde"
sysdba_sql "ALTER SESSION SET CONTAINER = AGENCE_PDB;
DECLARE v_id NUMBER; v_voyage NUMBER;
BEGIN
  SELECT MIN(id_voyage) INTO v_voyage FROM agence_app.voyages
  WHERE date_depart > SYSDATE + 30 AND places_restantes >= 6;
  FOR i IN 1 .. 3 LOOP
    agence_app.pkg_agence.p_creer_reservation(10 + i, v_voyage, 2, v_id);
  END LOOP;
  COMMIT;
END;
/
ALTER SESSION SET CONTAINER = CDB\$ROOT;
ALTER SYSTEM ARCHIVE LOG CURRENT;" >/dev/null
inserer_marqueur   # celui-ci reste dans le redo en ligne (pas encore archivé)

echo ">> 2. Photographie juste avant la panne"
etat_donnees "$BACKUPS_HOST/etat_avant_panne.txt" AGENCE_PDB AGENCE_APP
cat "$BACKUPS_HOST/etat_avant_panne.txt"

echo ">> 3. PANNE : suppression des fichiers de données de AGENCE_PDB (base ouverte)"
docker exec "$CONTAINER" bash -c "rm -fv $ORADATA_CT/XE/AGENCE_PDB/*.dbf"

echo ">> 4. Fermeture brutale de la PDB et tentative de réouverture"
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb CLOSE ABORT;" | grep -E "altered|ORA-" || true
sysdba_sql "ALTER PLUGGABLE DATABASE agence_pdb OPEN;" | grep -E "ORA-" || true
etat_pdbs
sysdba_sql "SET LINESIZE 150 PAGESIZE 50
COLUMN error FORMAT A20
COLUMN name FORMAT A55
SELECT r.file#, d.name, r.error FROM v\$recover_file r JOIN v\$datafile d ON d.file# = r.file#;"
echo ">> AGENCE_PDB est hors service ; la CDB et SERVICE_PDB restent ouvertes."
