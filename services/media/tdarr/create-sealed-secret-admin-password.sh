#!/usr/bin/bash
set -euo pipefail
script_dir=$(dirname $(realpath $0))

# The server only uses this to create the admin user when there are no users yet.
# https://docs.tdarr.io/docs/other/authentication
kubectl create secret generic \
    --dry-run=client \
    --namespace=media \
    tdarr-admin-password \
    --from-literal=password="$(openssl rand -hex 16)" \
    --output=yaml |
kubeseal --format=yaml --sealed-secret-file=$script_dir/resources/sealed-secret-tdarr-admin-password.yaml
