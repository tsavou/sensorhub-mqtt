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

### Manipulations de l'étape 3

**Preuve 1** : je publie `online` en retenu, puis je m'abonne après coup et je le reçois direct. Sans `-r`, l'abonné qui arrive après ne reçoit rien.

![Preuve 1](preuves/preuve-1-retenu.png)

**Preuve 2** : l'objet est connecté avec un testament, `pkill -9` le coupe et le broker publie `offline` à sa place. Avec Ctrl+D par contre, rien ne s'affiche.

![Preuve 2](preuves/preuve-2-testament.png)

**QoS** : avec `-q 1` des deux côtés, l'abonné reçoit `PUBLISH (q1)` et renvoie un `PUBACK`, et le publieur reçoit aussi un `PUBACK`. Si je relance l'abonné sans `-q 1`, la commande arrive en `q0` et l'abonné n'envoie plus de `PUBACK` (le publieur en reçoit quand même un du broker).

**9. Pourquoi QoS 1 impose-t-il de tolérer les doublons ? Quelle formulation de commande est tolérante : « monter de 1 °C » ou « régler à 20 °C » ?**

En QoS 1, si l'accusé de réception se perd, le message est renvoyé, donc il peut arriver deux fois. « Régler à 20 °C » est tolérante car reçue deux fois on reste à 20 °C, alors qu'avec « monter de 1 °C » on monterait de 2 °C.

**10. Pourquoi le statut online est-il publié en retenu, alors qu'un flux de mesures ne l'est généralement pas ?**

Le statut c'est un état, l'appli doit le connaître dès qu'elle s'ouvre sans attendre que l'objet republie. Pour les mesures, une nouvelle arrive toutes les quelques secondes donc garder la dernière n'apporte pas grand-chose.

**11. Le testament se déclenche-t-il quand un objet se déconnecte proprement ? Que doit alors publier l'objet lui-même ?**

Non, je l'ai vu avec Ctrl+D : la déconnexion est propre donc le broker n'envoie rien. L'objet doit publier lui-même `offline` en retenu avant de se déconnecter.

**12. Dans quel cas une mesure de température peut-elle rester en QoS 0 sans conséquence ?**

Quand les mesures sont envoyées souvent (toutes les 5 ou 10 s par exemple) : si une se perd, la suivante arrive juste après et la température n'a quasiment pas changé.

## Étape 4 — Contrat MQTT

Voir [docs/mqtt-contract.md](docs/mqtt-contract.md).

## Étape 5 — Mini-flotte simulée

### Palier A — Trois capteurs

Lancer les 3 capteurs (un par terminal, ou en arrière-plan avec `&`) depuis le dossier du projet :

```bash
./simulateur/capteur.sh thermo-01 salon
./simulateur/capteur.sh thermo-02 cuisine
./simulateur/capteur.sh thermo-03 chambre
```

Voir les mesures :

```bash
docker exec mosquitto mosquitto_sub -t 'sensorhub/+/telemetry' -v
```

Pourquoi la connexion reste ouverte : la boucle envoie ses mesures ligne par ligne dans un seul `mosquitto_pub -l` qui ne se ferme jamais, donc il n'y a qu'une connexion et le testament part bien si elle coupe brutalement.

**Preuve 3** : un abonné `sensorhub/+/telemetry` qui reçoit les mesures des 3 capteurs.

![Preuve 3](preuves/preuve-3-telemetry.png)

### Palier B — Détecter les pannes

```bash
# les 3 statuts s'affichent direct grâce au retenu
mq mosquitto_sub -t 'sensorhub/+/status' -v
# couper thermo-02 brutalement
docker exec mosquitto pkill -9 -f thermo-02
# le relancer
./simulateur/capteur.sh thermo-02 cuisine
```

**Preuve 4** : les 3 statuts au démarrage, `offline` après le `pkill -9`, puis `online` quand je le relance. Ensuite je l'arrête avec Ctrl+C et rien ne s'affiche.

![Preuve 4](preuves/preuve-4-superviseur.png)

Pourquoi Ctrl+C n'affiche pas `offline` : Ctrl+C arrête mon script, le `mosquitto_pub` dans le conteneur reçoit juste la fin de son entrée et se déconnecte proprement, donc le broker n'envoie pas le testament et le statut reste `online` alors que le capteur est arrêté.

### Palier C — Alerte et message invalide

```bash
# alerte au-dessus de 24 °C
./simulateur/superviseur.sh 24
# message invalide publié à la main
docker exec mosquitto mosquitto_pub -t sensorhub/thermo-01/telemetry -m '{"t":"21,5"}'
```

Pourquoi le réseau est une entrée non fiable : le broker transmet n'importe quel message sans vérifier son contenu, donc je peux recevoir un message mal formé, en double, en retard ou venant de n'importe qui. C'est à mon appli de vérifier chaque message et de ne pas planter dessus.

### Palier D (bonus) — Commande et accusé

Le capteur écoute `sensorhub/<id>/cmd` en QoS 1 sur une 2e connexion (`<id>-cmd`) et répond sur `ack`. La commande règle la période de mesure en secondes.

```bash
# terminal 1 : voir les commandes et les acks
mq mosquitto_sub -t 'sensorhub/thermo-01/#' -v
# terminal 2 : envoyer 2 fois la même commande
mq mosquitto_pub -t sensorhub/thermo-01/cmd -q 1 -m '{"v":1,"ts":"2026-12-09T16:00:00Z","cmd_id":"c-001","interval":2}'
mq mosquitto_pub -t sensorhub/thermo-01/cmd -q 1 -m '{"v":1,"ts":"2026-12-09T16:00:00Z","cmd_id":"c-001","interval":2}'
```

Je reçois 2 acks et la période reste à 2 s : comme la commande dit « régler à 2 s », la recevoir deux fois ne change rien.
