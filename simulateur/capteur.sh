#!/usr/bin/env bash
# Simule un capteur SensorHub
# Usage : ./capteur.sh <id> [lieu]     ex : ./capteur.sh thermo-01 salon

mq_pub() { docker exec -i mosquitto mosquitto_pub "$@"; }   # sans -t : pas de terminal dans un script

id=$1
lieu=${2:-salon}
interval=5   # période de mesure en secondes

if [ -z "$id" ]; then
  echo "Usage : $0 <id> [lieu]"
  exit 1
fi

# 1. on s'annonce : online, retenu, QoS 1
mq_pub -t "sensorhub/$id/status" -m online -q 1 -r

# 2. et 3. une seule connexion qui reste ouverte (-l), avec le testament offline
while true; do
  ts=$(date -u +%FT%TZ)
  temp="$((18 + RANDOM % 8)).$((RANDOM % 10))"
  hum=$((40 + RANDOM % 20))
  echo "{\"v\":1,\"ts\":\"$ts\",\"location\":\"$lieu\",\"temperature\":$temp,\"humidity\":$hum}"
  sleep "$interval"
done | mq_pub -i "$id" -t "sensorhub/$id/telemetry" -l \
  --will-topic "sensorhub/$id/status" --will-payload offline --will-qos 1 --will-retain
