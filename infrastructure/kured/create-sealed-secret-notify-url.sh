#!/usr/bin/bash
script_dir=$(dirname $(realpath $0))
cat <<'EOF'
Create a webhook in the Discord channel: Edit Channel > Integrations > Webhooks > New Webhook
  Name: Kured
  Icon: from https://kured.dev/img/kured.png
Save Changes, then Copy Webhook URL.
EOF
read -e -p 'enter webhook url > ' webhook_url

# kured sends notifications with shoutrrr, which expects discord://<token>@<webhook id>
# https://containrrr.dev/shoutrrr/v0.8/services/discord/
if [[ ! $webhook_url =~ ^https://(discord|discordapp)\.com/api/webhooks/([0-9]+)/([A-Za-z0-9_-]+)$ ]]; then
    echo "expected https://discord.com/api/webhooks/<webhook id>/<token>" >&2
    exit 1
fi
notify_url="discord://${BASH_REMATCH[3]}@${BASH_REMATCH[2]}"

mkdir -p $script_dir/templates
kubectl create secret generic \
    --dry-run=client \
    --namespace=kured \
    kured-notify-url \
    --from-literal=url="$notify_url" \
    --output=yaml |
kubeseal --format=yaml --sealed-secret-file=$script_dir/templates/sealed-secret-notify-url.yaml
