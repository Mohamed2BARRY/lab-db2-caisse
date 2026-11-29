#!/usr/bin/env bash
# Copie un script SQL dans le conteneur et l'execute avec le CLP Db2.
# Usage : ./scripts/executer_sql.sh sql/01_schema_et_donnees.sql
# Le resultat complet est ecrit dans logs/<nom_du_script>.log
set -u

CONTENEUR="${CONTENEUR:-db2}"
FICHIER="${1:?Usage : $0 chemin/vers/script.sql}"
[ -f "$FICHIER" ] || { echo "Fichier introuvable : $FICHIER"; exit 1; }

# Chemin absolu du script SQL, puis travail depuis la racine du depot :
# les journaux vont toujours dans <depot>/logs, d'ou que l'on lance.
FICHIER="$(cd "$(dirname "$FICHIER")" && pwd)/$(basename "$FICHIER")"
cd "$(dirname "$0")/.." || exit 1
NOM=$(basename "$FICHIER")
JOURNAL="logs/${NOM%.sql}.log"
mkdir -p logs

docker cp "$FICHIER" "$CONTENEUR:/database/$NOM" || exit 1
docker exec "$CONTENEUR" chmod 644 "/database/$NOM"

# -t : le point-virgule termine chaque instruction
# -v : affiche chaque instruction avant son resultat
# -f : lit le fichier
docker exec "$CONTENEUR" su - db2inst1 -c "db2 -tvf /database/$NOM" > "$JOURNAL" 2>&1
CODE=$?

# Codes retour du CLP : 0 = OK, 1 = aucune ligne, 2 = avertissement,
# 4 = erreur SQL, 8 = erreur systeme.
ERREURS=$(grep -cE "^SQL[0-9]+N" "$JOURNAL")
AVERTISSEMENTS=$(grep -cE "^SQL[0-9]+W" "$JOURNAL")

echo "$NOM : $ERREURS erreur(s), $AVERTISSEMENTS avertissement(s), code retour $CODE. Journal : $JOURNAL"
if [ "$ERREURS" -gt 0 ]; then
  grep -E "^SQL[0-9]+N" "$JOURNAL" | sort | uniq -c
fi

[ "$CODE" -lt 4 ]
