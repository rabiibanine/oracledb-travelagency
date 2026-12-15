#!/usr/bin/env bash
# =============================================================================
# 20_passer_archivelog.sh : passage de la CDB en mode ARCHIVELOG (phase B).
#
# En ARCHIVELOG, chaque redo log plein est copié (archivé) avant d'être
# réutilisé. Avec une sauvegarde + toutes les archives, on peut rejouer
# TOUTES les modifications : restauration complète, sans perte. C'est aussi
# ce qui permet les sauvegardes à chaud et la restauration d'une seule PDB.
#
# Étapes : destination des archives (/backups/arch, hors de oradata),
#          SHUTDOWN IMMEDIATE, STARTUP MOUNT, ALTER DATABASE ARCHIVELOG, OPEN,
#          bascule de journal pour produire une première archive.
# Usage    : ./scripts/shell/20_passer_archivelog.sh
# Résultat : "Database log mode  Archive Mode" et une première archive listée.
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

attendre_base
docker exec "$CONTAINER" bash -c "mkdir -p $BACKUPS_CT/arch"
echo ">> Mode actuel"
sysdba_sql "ARCHIVE LOG LIST"

echo ">> Destination des archives : $BACKUPS_CT/arch (survit à la perte de oradata)"
sysdba_sql "ALTER SYSTEM SET log_archive_dest_1 = 'LOCATION=$BACKUPS_CT/arch' SCOPE = SPFILE;
ALTER SYSTEM SET log_archive_format = 'arch_%t_%s_%r.arc' SCOPE = SPFILE;"

echo ">> Redémarrage en MOUNT et activation"
sysdba_sql "SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;" | grep -E "altered|opened|ORA-" || true
attendre_base

echo ">> Vérification"
sysdba_sql "ARCHIVE LOG LIST
ALTER SYSTEM ARCHIVE LOG CURRENT;
SET LINESIZE 150
COLUMN name FORMAT A60
SELECT sequence#, name, TO_CHAR(completion_time, 'HH24:MI:SS') AS fin
FROM v\$archived_log WHERE name LIKE '$BACKUPS_CT/arch/%' ORDER BY sequence#;"
