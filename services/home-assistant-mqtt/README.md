# Mosquitto

## Testing

Subscribe to all messages as the `readonly` user:

```sh
mosquitto_sub \
  --id test-$(hostname) \
  --host mqtt.home-assistant.int.fivebytestudios.com \
  --username readonly \
  --pw "$(kubectl --namespace=home-assistant get secret mqtt --template='{{index .data "readonly-password" | base64decode}}')" \
  --topic '#' \
  --verbose
```
