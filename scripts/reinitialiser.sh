#!/usr/bin/env bash
# Remet le lab a zero pour refaire le test.
#
# Usage :
#   ./scripts/reinitialiser.sh            purge le schema CAISSE et recharge
#                                         (environ 1 minute, Db2 reste en place)
#   ./scripts/reinitialiser.sh --complet  detruit le conteneur ET le volume,
#                                         reinstalle Db2 puis recharge
#                                         (15 a 20 minutes sous emulation)
set -u
cd "$(dirname "$0")/.."

if [ "${1:-}" = "--complet" ]; then
  echo "Reinitialisation complete : le conteneur et toutes ses donnees vont etre detruits."
  read -r -p "Confirmer ? (oui/non) " REPONSE
  [ "$REPONSE" = "oui" ] || { echo "Abandon."; exit 0; }

  docker compose down -v || exit 1
  # Conteneur et volumes crees hors de ce docker compose (par un
  # "docker run" manuel ou depuis un autre dossier) : on les supprime
  # aussi, sinon le "up" echouerait sur un nom de conteneur deja pris.
  docker rm -f db2 > /dev/null 2>&1
  docker volume rm db2data db2data_lab > /dev/null 2>&1
  docker compose up -d   || exit 1
  ./scripts/attendre_db2.sh || exit 1
else
  ./scripts/attendre_db2.sh || exit 1
  echo "Purge du schema CAISSE et des tables d'EXPLAIN..."
  # Sur une base deja vide, la purge renvoie des SQL0204N : c'est attendu.
  ./scripts/executer_sql.sh sql/00_purge.sql > /dev/null
  echo "Purge terminee (detail dans logs/00_purge.log)."
fi

./scripts/charger.sh
