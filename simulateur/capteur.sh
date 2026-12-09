#!/usr/bin/env bash
# Simule un capteur SensorHub
# Usage : ./capteur.sh <id> [lieu]     ex : ./capteur.sh thermo-01 salon

mq_pub() { docker exec -i mosquitto mosquitto_pub "$@"; }   # sans -t : pas de terminal dans un script

id=$1
lieu=${2:-salon}

if [ -z "$id" ]; then
  echo "Usage : $0 <id> [lieu]"
  exit 1
fi

# la période de mesure (en s) est dans un fichier pour que l'écoute des commandes puisse la changer
fichier_interval="/tmp/sensorhub-$id-interval"
echo 5 > "$fichier_interval"

# palier D : écoute de cmd en QoS 1, sur une 2e connexion avec un autre id (sinon les deux s'éjectent)
docker exec -i mosquitto mosquitto_sub -i "$id-cmd" -t "sensorhub/$id/cmd" -q 1 |
while read -r cmd; do
  n=$(echo "$cmd" | jq -e '.interval | numbers' 2>/dev/null) || {
    echo "[$id] commande invalide ignorée : $cmd"
    continue
  }
  cmd_id=$(echo "$cmd" | jq -r '.cmd_id // ""')
  echo "$n" > "$fichier_interval"   # « régler à N » : la même commande 2 fois donne le même résultat
  ts=$(date -u +%FT%TZ)
  mq_pub -t "sensorhub/$id/ack" -q 1 -m "{\"v\":1,\"ts\":\"$ts\",\"cmd_id\":\"$cmd_id\",\"result\":\"ok\",\"interval\":$n}"
  echo "[$id] commande $cmd_id reçue : période réglée à $n s"
done &

# à l'arrêt du script on coupe aussi l'écoute des commandes
trap 'docker exec mosquitto pkill -f "mosquitto_sub -i $id-cmd"' EXIT

# 1. on s'annonce : online, retenu, QoS 1
mq_pub -t "sensorhub/$id/status" -m online -q 1 -r

# 2. et 3. une seule connexion qui reste ouverte (-l), avec le testament offline
while true; do
  ts=$(date -u +%FT%TZ)
  temp="$((18 + RANDOM % 8)).$((RANDOM % 10))"
  hum=$((40 + RANDOM % 20))
  echo "{\"v\":1,\"ts\":\"$ts\",\"location\":\"$lieu\",\"temperature\":$temp,\"humidity\":$hum}"
  sleep "$(cat "$fichier_interval")"
done | mq_pub -i "$id" -t "sensorhub/$id/telemetry" -l \
  --will-topic "sensorhub/$id/status" --will-payload offline --will-qos 1 --will-retain
