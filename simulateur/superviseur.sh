#!/usr/bin/env bash
# Superviseur SensorHub : affiche les mesures et une ALERTE au-dessus du seuil
# Usage : ./superviseur.sh <seuil en °C>     ex : ./superviseur.sh 24

seuil=$1

if [ -z "$seuil" ]; then
  echo "Usage : $0 <seuil>"
  exit 1
fi

echo "Superviseur lancé, seuil d'alerte : $seuil °C"

# -i sans -t : sinon un \r s'ajoute en fin de ligne et fausse jq
# -F '%t %p' : le topic puis le payload sur une ligne
docker exec -i mosquitto mosquitto_sub -t 'sensorhub/+/telemetry' -F '%t %p' |
while read -r topic payload; do
  id=$(echo "$topic" | cut -d/ -f2)

  # on vérifie que le message respecte le contrat, sinon on passe au suivant
  temp=$(echo "$payload" | jq -e 'select(.v == 1 and (.ts | type) == "string") | .temperature | numbers' 2>/dev/null) || {
    echo "[$id] message invalide ignoré : $payload"
    continue
  }
  ts=$(echo "$payload" | jq -r '.ts // "?"')

  # bash ne compare pas les décimaux, on compare avec jq
  if jq -e -n --argjson t "$temp" --argjson s "$seuil" '$t > $s' > /dev/null; then
    echo "ALERTE $id : $temp °C > $seuil °C ($ts)"
  else
    echo "$id : $temp °C ($ts)"
  fi
done
