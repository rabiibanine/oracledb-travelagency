#!/usr/bin/env bash
# =============================================================================
# build.sh : compile le rapport (rapport.tex -> rapport.pdf) avec XeLaTeX.
# Deux passes : la première écrit la table des matières, la seconde l'utilise.
# Prérequis : TeX Live avec xelatex, fontspec et babel-french.
# Les polices sont dans fonts/ : rien à installer.
# Usage : ./report/build.sh
# =============================================================================
set -euo pipefail
cd "$(dirname "$0")"
for passe in 1 2; do
  xelatex -interaction=nonstopmode -halt-on-error rapport.tex >/dev/null \
    || { echo "Erreur de compilation (passe $passe), voir report/rapport.log"; exit 1; }
done
rm -f rapport.aux rapport.out rapport.toc
echo ">> report/rapport.pdf généré"
