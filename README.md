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

**5. `{"t": "21,5"}` est du JSON valide, et le broker l'a accepté. En quoi ne respecte-t-il pas le contrat, et qui doit le détecter ?**

Il manque `v` et `ts`, le champ s'appelle `t` au lieu de `temperature`, et la valeur est du texte avec une virgule au lieu d'un nombre. Dans mon test le broker l'a transmis sans rien dire car il ne lit pas le contenu, c'est donc à l'appli qui reçoit de vérifier le message et de l'ignorer.

**6. Pourquoi le champ ts est-il écrit par l'objet et non par l'application à la réception ? Donnez un scénario concret où la différence se voit.**

Parce que l'heure où on reçoit le message n'est pas forcément l'heure de la mesure. Par exemple si un capteur perd le Wi-Fi pendant 20 min, il garde ses 4 mesures et les envoie d'un coup quand ça revient : sans `ts` elles auraient toutes la même heure.

**7. À quoi sert le champ v du payload ?**

C'est la version du format. Comme ça si on fait évoluer le format plus tard, l'appli sait quelle version elle reçoit et ça ne casse pas les applis déjà installées.

**8. Pour des capteurs LoRaWAN qui envoient une mesure par heure sur un réseau facturé à l'octet, choisiriez-vous JSON ou binaire ? Pourquoi ?**

Je choisirais du binaire : le même message fait environ 15 octets au lieu de 70 en JSON, donc sur un réseau facturé à l'octet ça revient bien moins cher. Par contre on perd la lisibilité et il faut un fichier `.proto` et du code généré des deux côtés.
