# sensorhub-mqtt

Séance 07 — organiser et fiabiliser les messages MQTT.

Broker : celui de la séance 06 (`cd ../sensorhub-broker && docker compose up -d`).

## Questions

**1. Pourquoi mettre le lieu de l'objet (« salon », « serre nord ») dans le payload plutôt que dans le topic ?**

Parce que le lieu peut changer si on déplace le capteur, alors que son id reste le même. Si je mets le lieu dans le topic, l'adresse change à chaque déplacement et l'appli abonnée à l'ancien topic ne reçoit plus rien.

**2. Que reçoit le terminal 1 dans l'expérience ci-dessus ? Pourquoi pas le message status ?**

J'ai reçu les deux messages telemetry (device-01 et device-02) mais pas le status. Le `+` remplace seulement le niveau de l'id, le dernier niveau doit donc être exactement `telemetry`.

**3. Pourquoi un objet ne doit-il jamais publier sur cmd ?**

`cmd` sert uniquement à l'appli pour envoyer des ordres aux objets. Si un objet publiait dessus, il recevrait son propre message et on ne saurait plus qui a envoyé la commande.

**4. Quelle est la différence entre + et # ? Donnez un exemple de filtre pour chacun.**

`+` remplace un seul niveau, alors que `#` remplace tous les niveaux qui suivent (et doit être à la fin). Par exemple `serre/+/status` pour le statut de tous les objets, et `serre/device-01/#` pour tous les messages de device-01.
