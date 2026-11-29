#!/usr/bin/env bash
# Attend que Db2 soit pret : initialisation terminee ET base joignable.
# Usage : ./scripts/attendre_db2.sh
set -u

CONTENEUR="${CONTENEUR:-db2}"
DELAI_MAX="${DELAI_MAX:-1800}"   # 30 minutes, l'emulation x86 est lente

if ! docker ps --format '{{.Names}}' | grep -qx "$CONTENEUR"; then
  echo "Le conteneur '$CONTENEUR' ne tourne pas. Lancez : docker compose up -d"
  exit 1
fi

# On ne lit que les logs du demarrage en cours : apres un redemarrage,
# les anciens logs contiennent deja "Setup has completed".
DEMARRAGE=$(docker inspect -f '{{.State.StartedAt}}' "$CONTENEUR")
debut=$(date +%s)
echo "Attente de Db2 (jusqu'a $((DELAI_MAX / 60)) minutes)..."

until docker logs --since "$DEMARRAGE" "$CONTENEUR" 2>&1 | grep -q "Setup has completed" \
   && docker exec "$CONTENEUR" su - db2inst1 -c "db2 connect to testdb > /dev/null && db2 terminate > /dev/null" 2>/dev/null
do
  if ! docker ps --format '{{.Names}}' | grep -qx "$CONTENEUR"; then
    echo "Le conteneur s'est arrete. Dernieres lignes des logs :"
    docker logs --tail 40 "$CONTENEUR"
    exit 1
  fi
  if [ $(( $(date +%s) - debut )) -ge "$DELAI_MAX" ]; then
    echo "Delai depasse. Dernieres lignes des logs :"
    docker logs --tail 40 "$CONTENEUR"
    exit 1
  fi
  printf "."
  sleep 15
done

echo
echo "Db2 est pret ($(( ($(date +%s) - debut) / 60 )) min)."
