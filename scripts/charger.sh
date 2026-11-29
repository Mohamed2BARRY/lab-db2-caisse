#!/usr/bin/env bash
# Deroule les trois scripts SQL du lab, dans l'ordre :
#   01  modele, commentaires de catalogue et donnees
#   02  exploration, profilage, anomalies, plans d'execution
#   03  table de rejets alimentee par le job Talaxie
# A lancer sur une base vide (apres ./scripts/reinitialiser.sh) :
# rejoues sur une base deja chargee, les CREATE echouent.
#
# Usage : ./scripts/charger.sh
set -u
cd "$(dirname "$0")/.." || exit 1

./scripts/attendre_db2.sh || exit 1

ECHEC=0
for SCRIPT in sql/01_schema_et_donnees.sql sql/02_exploration.sql sql/03_table_rejets.sql; do
  echo
  echo "=== $SCRIPT"
  ./scripts/executer_sql.sh "$SCRIPT" || ECHEC=1
done

echo
if [ "$ECHEC" -eq 0 ]; then
  echo "Les trois scripts sont passes. Resultats detailles dans logs/."
  echo "Comparez logs/02_exploration.log au tableau 'Resultats attendus' du README."
else
  echo "Au moins un script a renvoye des erreurs : voir le detail ci-dessus et dans logs/."
  exit 1
fi
