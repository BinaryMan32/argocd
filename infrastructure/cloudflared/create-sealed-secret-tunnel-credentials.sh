#!/usr/bin/bash
# Usage: create-sealed-secret-tunnel-credentials.sh <tunnel>
# <tunnel> is the key in cloudflared tunnels, for example griffin
script_dir=$(dirname $(realpath $0))
tunnel=${1:?usage: $0 <tunnel>}
secret_name="cloudflared-${tunnel}-tunnel-credentials"

echo "Create the tunnel first (see README.md):"
echo "  cloudflared tunnel login"
echo "  cloudflared tunnel create griffin"
read -e -p 'enter path to tunnel credentials file (~/.cloudflared/<UUID>.json) > ' credentials_file

kubectl create secret generic \
    --dry-run=client \
    --namespace=cloudflare \
    "${secret_name}" \
    --from-file=credentials.json="${credentials_file/#\~/$HOME}" \
    --output=yaml |
kubeseal --format=yaml --sealed-secret-file="$script_dir/templates/sealed-secret-tunnel-credentials-${tunnel}.yaml"
