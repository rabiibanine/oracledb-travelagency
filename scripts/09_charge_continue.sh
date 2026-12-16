#!/bin/bash
# =============================================================================
# 09_charge_continue.sh : les "requêtes continues" sur SERVICE_PDB (sujet 6).
#
# Toutes les secondes : une NOUVELLE connexion du compte COMPTA à SERVICE_PDB,
# une écriture (INSERT + COMMIT) et une lecture (COUNT). Une ligne s'affiche
# à chaque passage :   20:41:07  SERVICE_PDB OK  (153 opérations)
# Si SERVICE_PDB tombait, on verrait des lignes ERREUR.
#
# Lancer : dans un DEUXIÈME terminal, AVANT la panne, et le laisser tourner :
#            docker exec -it oracle-agence /scripts/09_charge_continue.sh
#          Ctrl+C pour arrêter.
# Ensuite : sqlplus / as sysdba @/scripts/10_continuite.sql
# =============================================================================
set -u

CONNEXION='compta/"Compta_2026"@localhost:1521/service_pdb'
LANCEMENT=$(date +%s)        # identifie ce lancement (secondes depuis 1970)

echo "Charge continue sur SERVICE_PDB (lancement $LANCEMENT). Ctrl+C pour arrêter."
while true; do
  # sqlplus -s : silencieux ; -L : une seule tentative de connexion.
  # Le texte entre <<EOF et EOF est envoyé à sqlplus comme si on le tapait.
  if ! sqlplus -s -L "$CONNEXION" <<EOF
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF HEADING OFF PAGESIZE 0
INSERT INTO operations (lancement, montant) VALUES ($LANCEMENT, ROUND(DBMS_RANDOM.VALUE(1, 100), 2));
COMMIT;
SELECT TO_CHAR(SYSDATE, 'HH24:MI:SS') || '  SERVICE_PDB OK  (' || COUNT(*) || ' opérations)'
FROM   operations WHERE lancement = $LANCEMENT;
EXIT
EOF
  then
    echo "$(date +%T)  ERREUR : SERVICE_PDB ne répond pas"
  fi
  sleep 1
done
