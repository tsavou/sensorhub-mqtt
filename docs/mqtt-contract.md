# Contrat MQTT — SensorHub

Ce fichier remplace mon `TOPICS.md` de l'atelier 06, où j'avais mis le lieu dans le topic (`sensorhub/salon/temperature`).

## 1. Les échanges entre les capteurs et l'appli

| Qui publie | Qui écoute | Quoi |
|---|---|---|
| capteur | appli | les mesures |
| capteur (ou le broker avec le testament) | appli | en ligne / hors ligne |
| appli | capteur | une commande (changer la période de mesure) |
| capteur | appli | l'accusé de la commande |

## 2. Le gabarit des topics

```
sensorhub/{id-capteur}/{telemetry|status|cmd|ack}
```

- l'id est stable et en minuscules : `thermo-01`, `thermo-02`…
- je mets le lieu dans le payload (`location`) et pas dans le topic, comme ça si je déplace un capteur son topic ne change pas
- je ne répète pas l'id dans le payload vu qu'il est déjà dans le topic
- pour recevoir toutes les mesures j'ai juste à m'abonner à `sensorhub/+/telemetry`

## 3. Les payloads

| Topic | Sens | QoS | Retenu | Exemple de payload |
|---|---|---|---|---|
| `sensorhub/{id}/telemetry` | objet → app | 0 | non | `{"v":1,"ts":"2026-12-09T14:05:00Z","location":"salon","temperature":21.5,"humidity":48}` |
| `sensorhub/{id}/status` | objet → app | 1 | oui | `online` / `offline` |
| `sensorhub/{id}/cmd` | app → objet | 1 | non | `{"v":1,"ts":"2026-12-09T14:10:00Z","cmd_id":"c-001","interval":10}` |
| `sensorhub/{id}/ack` | objet → app | 1 | non | `{"v":1,"ts":"2026-12-09T14:10:01Z","cmd_id":"c-001","result":"ok","interval":10}` |

Les champs :

- `v` : la version du format (1 pour l'instant)
- `ts` : la date de la mesure ou du message, écrite par celui qui envoie, en ISO 8601 UTC (avec le `Z`)
- `temperature` : en °C, un nombre avec un point
- `humidity` : en %, un nombre
- `location` : le lieu du capteur (`salon`, `serre nord`…)
- `cmd_id` : l'identifiant de la commande, je le renvoie dans l'ack pour savoir à quelle commande il répond
- `interval` : la période de mesure en secondes. La commande veut dire « régler à N s » et pas « augmenter de N », pour que ça marche même si elle arrive deux fois

## 4. QoS et retenu : mes justifications

- **telemetry** : QoS 0 car j'envoie une mesure toutes les 5 s, si une se perd la suivante arrive juste après. Pas retenu car c'est un flux de mesures et pas un état.
- **status** : QoS 1 et retenu, comme ça l'appli a la liste des capteurs et leur état dès qu'elle s'abonne, sans attendre qu'ils republient. Le `offline` est publié par le broker grâce au testament, lui aussi en retenu.
- **cmd** : QoS 1 car je ne veux pas perdre une commande. Un doublon n'est pas grave car « régler à N » donne le même résultat. Je ne la mets pas en retenu, sinon le capteur la recevrait à nouveau à chaque reconnexion.
- **ack** : QoS 1 pour que l'appli sache à coup sûr si la commande a été appliquée. Pas retenu car c'est juste une réponse ponctuelle.

Je n'ai rien mis en QoS 2 : aucun message n'a besoin d'arriver « exactement une fois » (pas de comptage ou de facturation) et c'est le plus lent.

## 5. Vérification dans le terminal

Le dernier statut retenu : je publie `online` en retenu, puis je m'abonne après et je le reçois direct.

```bash
mq mosquitto_pub -t sensorhub/thermo-01/status -m online -q 1 -r
mq mosquitto_sub -t 'sensorhub/+/status' -v
# → sensorhub/thermo-01/status online
```

Le testament : je coupe le capteur brutalement et le broker publie `offline` à sa place.

```bash
# terminal 1
mq mosquitto_sub -t 'sensorhub/+/status' -v
# terminal 2
mq mosquitto_pub -t sensorhub/thermo-01/status -m online -q 1 -r
mq mosquitto_pub -i thermo-01 -t sensorhub/thermo-01/telemetry -l \
  --will-topic sensorhub/thermo-01/status --will-payload offline --will-qos 1 --will-retain
# terminal 3
mq pkill -9 mosquitto_pub
# → terminal 1 : online puis offline
```
