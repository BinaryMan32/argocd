#!/usr/bin/bash
# Seals the credentials ArgoCD uses to read released Helm charts in the private OCI repository
# ghcr.io/panakal-art-ltd/charts, as repository panakal-art-ltd-charts-read.
#
# Usage: panakal-art-ltd/create-sealed-secret-charts-read.sh
# Prompts for a GitHub username and a classic personal access token with only read:packages.
set -euo pipefail
script_dir=$(dirname "$(realpath "$0")")

read -e -p 'enter GitHub username > ' github_username
read -e -s -p 'enter classic token with only read:packages > ' github_token
echo

if [[ ! $github_username =~ ^[A-Za-z0-9-]+$ ]]; then
    echo "invalid GitHub username '$github_username'" >&2
    exit 1
fi
# A classic token is ghp_ and 36 letters and digits: this also catches a token pasted twice
if [[ ! $github_token =~ ^ghp_[A-Za-z0-9]{36}$ ]]; then
    echo "invalid token: expected a classic token, ghp_ and 36 letters and digits (got ${#github_token} characters)" >&2
    exit 1
fi

# The token goes through stdin, so it never appears in the process list
printf '%s' "$github_token" |
kubectl create secret generic \
    --dry-run=client \
    --namespace=argocd \
    panakal-art-ltd-charts-read \
    --from-literal=type=helm \
    --from-literal=name=panakal-art-ltd-charts \
    --from-literal=url=ghcr.io/panakal-art-ltd/charts \
    --from-literal=enableOCI=true \
    --from-literal=username="$github_username" \
    --from-file=password=/dev/stdin \
    --output=yaml |
kubectl label --filename=- --local --output=yaml argocd.argoproj.io/secret-type=repository |
kubeseal --format=yaml --sealed-secret-file="$script_dir/templates/sealed-secret-charts-read.yaml"

echo "created panakal-art-ltd/templates/sealed-secret-charts-read.yaml"
