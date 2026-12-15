#!/usr/bin/env bash
# =============================================================================
# 00_preparer_hote.sh : prépare les dossiers de l'hôte avant le premier démarrage.
#
# Crée oradata/ et backups/{froid,chaud,rman,arch} et les rend accessibles en
# écriture à l'utilisateur oracle du conteneur (uid 54321).
# Usage    : ./scripts/shell/00_preparer_hote.sh
# Résultat : dossiers créés, prêts pour "docker compose up -d".
# =============================================================================
set -euo pipefail
source "$(dirname "$0")/env.sh"

mkdir -p "$ORADATA_HOST" "$BACKUPS_HOST"/{froid,chaud,rman,arch}

# L'utilisateur oracle du conteneur (uid 54321) doit pouvoir écrire dans ces dossiers.
# chmod 777 évite d'avoir besoin de sudo/chown (acceptable pour un environnement de TP).
chmod 777 "$ORADATA_HOST" "$BACKUPS_HOST" "$BACKUPS_HOST"/*

[[ -f "$REPO_ROOT/.env" ]] || { cp "$REPO_ROOT/.env.example" "$REPO_ROOT/.env"; echo ">> .env créé depuis .env.example"; }

# Ajoute à un .env existant les variables apparues depuis dans .env.example
while IFS= read -r ligne; do
  [[ "$ligne" =~ ^([A-Z_]+)= ]] || continue
  grep -q "^${BASH_REMATCH[1]}=" "$REPO_ROOT/.env" || { echo "$ligne" >> "$REPO_ROOT/.env"; echo ">> .env : ${BASH_REMATCH[1]} ajoutée"; }
done < "$REPO_ROOT/.env.example"
echo ">> Dossiers prêts : $ORADATA_HOST et $BACKUPS_HOST"
