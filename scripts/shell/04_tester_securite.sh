#!/usr/bin/env bash
# =============================================================================
# 04_tester_securite.sh : prouve que chaque règle de sécurité de la phase 2
# fonctionne (privilèges, rôles, quotas, profils de mots de passe et de
# ressources). Chaque test affiche [OK] ou [ÉCHEC] avec le résultat obtenu.
#
# Prérequis : 03_creer_utilisateurs.sh exécuté.
# Usage     : ./scripts/shell/04_tester_securite.sh
# Résultat  : tous les tests à [OK] ; code de sortie 1 si au moins un échec.
# Effets    : aucun durable. Les objets et comptes de test sont supprimés.
# =============================================================================
set -uo pipefail          # pas de -e : on veut voir tous les tests, même en échec
source "$(dirname "$0")/env.sh"

SERVICE="//localhost:1521/agence_pdb"   # service de la PDB, vu depuis le conteneur
NB_ECHECS=0

# executer_sql CONNEXION SQL : exécute du SQL après "CONNECT <CONNEXION>".
# Attention : SQL*Plus attend UN ordre SQL par ligne (sinon ORA-00933/00922).
# On passe par /nolog + CONNECT pour éviter les problèmes de guillemets du shell
# avec les mots de passe contenant des caractères spéciaux.
executer_sql() {
  printf 'CONNECT %s\nSET FEEDBACK ON HEADING OFF\n%s\nEXIT\n' "$1" "$2" \
    | docker exec -i "$CONTAINER" sqlplus -S -L /nolog 2>&1
}

# tester DESCRIPTION ATTENDU CONNEXION SQL
#   ATTENDU = "OK"        : aucune erreur ORA- ne doit apparaître
#   ATTENDU = "ORA-xxxxx" : cette erreur précise doit apparaître
tester() {
  local description="$1" attendu="$2" sortie obtenu
  sortie="$(executer_sql "$3" "$4")"
  obtenu="$(grep -o 'ORA-[0-9]\{5\}' <<<"$sortie" | head -1)"
  obtenu="${obtenu:-OK}"
  # Alignement : printf compte les octets, pas les caractères accentués
  local espaces=$(( 62 - ${#description} )); (( espaces < 1 )) && espaces=1
  description="$description$(printf '%*s' "$espaces" '')"
  if [[ "$obtenu" == "$attendu" ]]; then
    printf '[OK]     %s attendu %-9s obtenu %s\n' "$description" "$attendu" "$obtenu"
  else
    printf '[ÉCHEC]  %s attendu %-9s obtenu %s\n' "$description" "$attendu" "$obtenu"
    sed 's/^/           | /' <<<"$sortie" | head -8
    NB_ECHECS=$((NB_ECHECS + 1))
  fi
}

ADMIN="agence_admin/\"$AGENCE_ADMIN_PASSWORD\"@$SERVICE"
DEV="agence_dev/\"$AGENCE_DEV_PASSWORD\"@$SERVICE"
LECTEUR="agence_lecteur/\"$AGENCE_LECTEUR_PASSWORD\"@$SERVICE"
SYSDBA="/ AS SYSDBA"
PDB=$'ALTER SESSION SET CONTAINER = AGENCE_PDB;\n'

attendre_base
echo
echo "=== 1. Compte lecture seule (AGENCE_LECTEUR) ==="
tester "Lecture des réservations autorisée"            OK        "$LECTEUR" \
  "SELECT COUNT(*) FROM agence_app.reservations;"
tester "INSERT refusé (pas de privilège d'écriture)"   ORA-01031 "$LECTEUR" \
  "INSERT INTO agence_app.destinations (pays, ville, continent) VALUES ('Test', 'Test', 'Europe');"
tester "CREATE TABLE refusé"                           ORA-01031 "$LECTEUR" \
  "CREATE TABLE essai (x NUMBER);"

# Limite SESSIONS_PER_USER = 1 : une première session reste ouverte 10 s en
# arrière-plan, la deuxième doit être refusée.
executer_sql "$LECTEUR" "EXEC DBMS_SESSION.SLEEP(10)" >/dev/null &
SESSION_FOND=$!
sleep 4
tester "2e session simultanée refusée (SESSIONS_PER_USER 1)" ORA-02391 "$LECTEUR" \
  "SELECT 1 FROM dual;"
wait "$SESSION_FOND"

echo
echo "=== 2. Compte développeur (AGENCE_DEV) ==="
tester "INSERT dans CLIENTS autorisé (annulé ensuite)" OK        "$DEV" \
  "INSERT INTO agence_app.clients (nom, prenom, email) VALUES ('Test', 'Dev', 'test.dev@exemple.ma');
ROLLBACK;"
tester "Modification du journal d'audit refusée"       ORA-01031 "$DEV" \
  "DELETE FROM agence_app.reservations_audit;"
tester "CREATE USER refusé (réservé à l'admin)"        ORA-01031 "$DEV" \
  "CREATE USER pirate IDENTIFIED BY \"Pirate_2026\";"
tester "Création d'une table dans son schéma"          OK        "$DEV" \
  "CREATE TABLE test_quota (donnees CHAR(2000));"
# Quota de 20 Mo : 15 000 lignes de 2 000 octets = 30 Mo, on doit être bloqué
tester "Dépassement du quota de 20 Mo refusé"          ORA-01536 "$DEV" \
  "BEGIN FOR i IN 1 .. 15000 LOOP INSERT INTO test_quota VALUES ('x'); END LOOP; COMMIT; END;
/"
tester "Nettoyage de la table de test"                 OK        "$DEV" \
  "DROP TABLE test_quota PURGE;"

echo
echo "=== 3. Compte administrateur (AGENCE_ADMIN) ==="
tester "Lecture du dictionnaire (V\$DATAFILE)"         OK        "$ADMIN" \
  "SELECT COUNT(*) FROM v\$datafile;"
tester "Création + attribution de rôle + suppression d'un compte" OK "$ADMIN" \
  "CREATE USER temp_test IDENTIFIED BY \"Nouveau_2026\" PROFILE prof_lecture;
   GRANT role_agence_lecture TO temp_test;
   DROP USER temp_test;"

echo
echo "=== 4. Profils de mots de passe ==="
tester "Mot de passe trop faible refusé (fonction de complexité)" ORA-28003 "$SYSDBA" \
  "${PDB}CREATE USER test_faible IDENTIFIED BY \"abc\" PROFILE prof_dev;"

# FAILED_LOGIN_ATTEMPTS 3 (PROF_ADMIN) : on utilise un compte jetable pour ne
# pas verrouiller les vrais comptes.
executer_sql "$SYSDBA" "${PDB}CREATE USER test_verrou IDENTIFIED BY \"Verrou#Test_99\" PROFILE prof_admin;
GRANT CREATE SESSION TO test_verrou;" >/dev/null
for essai in 1 2 3; do
  tester "Tentative $essai avec un mauvais mot de passe"   ORA-01017 "test_verrou/\"Mauvais_mdp$essai\"@$SERVICE" \
    "SELECT 1 FROM dual;"
done
tester "4e tentative, bon mot de passe : compte verrouillé" ORA-28000 "test_verrou/\"Verrou#Test_99\"@$SERVICE" \
  "SELECT 1 FROM dual;"
executer_sql "$SYSDBA" "${PDB}DROP USER test_verrou;" >/dev/null

echo
if (( NB_ECHECS == 0 )); then
  echo ">> Tous les tests de sécurité sont passés."
else
  echo ">> $NB_ECHECS test(s) en échec."
  exit 1
fi
