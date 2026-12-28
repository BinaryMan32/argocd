# Mosquitto

## Ports

| Port | Encrypted | Used by |
| --- | --- | --- |
| 1883 | No | Tasmota devices, Home Assistant (inside the cluster) |
| 8883 | Yes | Other computers |

The standard Tasmota firmware for ESP8266 devices doesn't support encryption.

## Testing

Subscribe to all messages as the `readonly` user:

```sh
mosquitto_sub \
  --id test-$(hostname) \
  --host mqtt.home-assistant.int.fivebytestudios.com \
  --port 8883 \
  --tls-use-os-certs \
  --username readonly \
  --pw "$(kubectl --namespace=home-assistant get secret mqtt --template='{{index .data "readonly-password" | base64decode}}')" \
  --topic '#' \
  --verbose
```
