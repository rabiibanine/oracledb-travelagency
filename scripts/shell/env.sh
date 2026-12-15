#!/usr/bin/env bash
# =============================================================================
# env.sh : variables et fonctions communes à tous les scripts shell.
# À "sourcer" (source scripts/shell/env.sh), pas à exécuter directement.
# =============================================================================

# Racine du dépôt (calculée à partir de l'emplacement de ce fichier)
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# Chargement du fichier .env s'il existe (mots de passe de démo, nom du conteneur)
if [[ -f "$REPO_ROOT/.env" ]]; then
  set -a; source "$REPO_ROOT/.env"; set +a
fi

CONTAINER="${ORACLE_CONTAINER:-oracle-agence}"   # Nom du conteneur Docker
ORADATA_HOST="$REPO_ROOT/oradata"                # Fichiers de la base, côté hôte
BACKUPS_HOST="$REPO_ROOT/backups"                # Sauvegardes, côté hôte
ORADATA_CT="/opt/oracle/oradata"                 # Fichiers de la base, côté conteneur
BACKUPS_CT="/backups"                            # Sauvegardes, côté conteneur
SCRIPTS_CT="/scripts"                            # Scripts, côté conteneur

# sql_sysdba FICHIER [ARGS...] : exécute un script SQL en tant que SYSDBA dans le conteneur.
# L'authentification se fait par l'OS (utilisateur oracle), aucun mot de passe nécessaire.
sql_sysdba() {
  local script="$1"; shift
  docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba @"$SCRIPTS_CT/$script" "$@"
}

# sql_utilisateur COMPTE MOT_DE_PASSE PDB FICHIER : exécute un script SQL avec un
# compte nominatif (ex. AGENCE_DEV). Connexion par /nolog + CONNECT pour que les
# caractères spéciaux du mot de passe ne posent pas de problème au shell.
sql_utilisateur() {
  local compte="$1" mdp="$2" pdb="$3" script="$4"
  printf 'CONNECT %s/"%s"@//localhost:1521/%s\n@%s\n' "$compte" "$mdp" "$pdb" "$SCRIPTS_CT/$script" \
    | docker exec -i "$CONTAINER" sqlplus -S -L /nolog
}

# sysdba_sql "ORDRES SQL" : exécute des ordres SQL (texte) en SYSDBA dans le conteneur.
sysdba_sql() {
  printf '%s\nEXIT\n' "$1" | docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba
}

# rman_script FICHIER : exécute un fichier de commandes RMAN (scripts/rman/...)
# connecté à la CDB (target /). La sortie est aussi enregistrée dans backups/logs/.
rman_script() {
  local fichier="$1" journal
  journal="$BACKUPS_CT/logs/$(basename "$fichier" .rman)_$(date +%Y%m%d_%H%M%S).log"
  docker exec "$CONTAINER" mkdir -p "$BACKUPS_CT/logs"
  docker exec -i "$CONTAINER" rman target / cmdfile="$SCRIPTS_CT/$fichier" log="$journal" >/dev/null
  local code=$?
  docker exec "$CONTAINER" cat "$journal"
  return $code
}

# etat_donnees FICHIER_HOTE PDB PROPRIETAIRE : photographie des données d'un schéma
# (nombre de lignes + empreinte par table), écrite dans FICHIER_HOTE.
etat_donnees() {
  docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba \
    @"$SCRIPTS_CT/sql/90_verif/00_etat_donnees.sql" "$2" "$3" | grep '|' > "$1"
}

# comparer_etats REFERENCE ACTUEL : affiche les différences entre deux photographies.
comparer_etats() {
  if diff -q "$1" "$2" >/dev/null; then
    echo ">> Données identiques à la référence ($(wc -l < "$1") tables comparées)."
  else
    echo ">> DIFFÉRENCES avec la référence :"; diff "$1" "$2" | sed 's/^/   /'
    return 1
  fi
}

# etat_pdbs : affiche l'état des PDB (sans attendre qu'elles soient ouvertes)
etat_pdbs() {
  sysdba_sql "SET HEADING OFF FEEDBACK OFF
SELECT RPAD(name, 12) || ' ' || open_mode FROM v\$pdbs ORDER BY con_id;" | grep -v '^$'
}

# inserer_marqueur : insère dans AGENCE_APP.CLIENTS un client "MARQUEUR" horodaté.
# Inséré APRÈS une sauvegarde, il permet de savoir si la restauration a pu
# rejouer les modifications postérieures (ARCHIVELOG) ou non (NOARCHIVELOG).
inserer_marqueur() {
  sysdba_sql "ALTER SESSION SET CONTAINER = AGENCE_PDB;
INSERT INTO agence_app.clients (nom, prenom, email)
VALUES ('MARQUEUR', TO_CHAR(SYSTIMESTAMP, 'HH24:MI:SS'),
        'marqueur.' || TO_CHAR(SYSTIMESTAMP, 'YYYYMMDDHH24MISSFF3') || '@test.ma');
COMMIT;" >/dev/null
  echo ">> Marqueur inséré dans AGENCE_APP.CLIENTS ($(compter_marqueurs) marqueur(s) au total)"
}

# compter_marqueurs : nombre de clients MARQUEUR dans AGENCE_PDB
compter_marqueurs() {
  sysdba_sql "SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER = AGENCE_PDB;
SELECT COUNT(*) FROM agence_app.clients WHERE nom = 'MARQUEUR';" | grep -o '[0-9]\+' | tail -1
}

# attendre_base : attend que la CDB et toutes les PDB soient ouvertes en READ WRITE.
# L'image complète gvenzl/oracle-xe:21 n'a pas de HEALTHCHECK Docker, et la CDB
# est ouverte quelques secondes avant les PDB : on interroge donc V$DATABASE et
# V$PDBS jusqu'à ce que la requête renvoie une ligne contenant exactement PRET
# (grep -x : en cas d'erreur, SQL*Plus réaffiche la requête, qui contient aussi 'PRET').
attendre_base() {
  local requete="SELECT 'PRET' FROM v\$database WHERE open_mode = 'READ WRITE'
    AND NOT EXISTS (SELECT 1 FROM v\$pdbs WHERE name <> 'PDB\$SEED' AND open_mode <> 'READ WRITE');"
  # Conteneur arrêté (par exemple après un redémarrage de la machine) : on le relance
  if [[ "$(docker inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" != "true" ]]; then
    echo ">> Conteneur $CONTAINER arrêté : démarrage (docker compose up -d)..."
    (cd "$REPO_ROOT" && docker compose up -d)
  fi
  echo ">> Attente de la base Oracle ($CONTAINER)..."
  until echo "$requete" | docker exec -i "$CONTAINER" sqlplus -S -L / as sysdba 2>/dev/null | grep -qx "PRET"; do
    sleep 5
  done
  echo ">> Base prête."
}
