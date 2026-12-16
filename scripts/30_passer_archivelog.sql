-- =============================================================================
-- 30_passer_archivelog.sql : passe la CDB en mode ARCHIVELOG.
--
-- NOARCHIVELOG : un redo log plein est simplement réécrit => l'historique des
--                modifications est perdu.
-- ARCHIVELOG   : chaque redo log plein est d'abord COPIÉ (archivé). Avec une
--                sauvegarde + toutes les archives, on peut rejouer TOUTES les
--                modifications : restauration complète, sans perte. C'est aussi
--                ce qui permet la sauvegarde à chaud et la restauration d'UNE PDB.
--
-- Le mode se change base MONTÉE (pas ouverte) : il faut donc redémarrer.
-- Lancer   : sqlplus / as sysdba @/scripts/30_passer_archivelog.sql
-- Résultat : "Database log mode   Archive Mode", destination /backups/arch.
-- =============================================================================
ARCHIVE LOG LIST

-- Les archives vont dans /backups/arch : un autre volume que les fichiers de
-- la base, pour survivre à leur perte.
HOST mkdir -p /backups/arch
ALTER SYSTEM SET log_archive_dest_1 = 'LOCATION=/backups/arch' SCOPE = SPFILE;

SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;

-- Preuve : mode archivé, et une première archive créée à la main
ARCHIVE LOG LIST
ALTER SYSTEM ARCHIVE LOG CURRENT;
HOST ls -l /backups/arch

EXIT
