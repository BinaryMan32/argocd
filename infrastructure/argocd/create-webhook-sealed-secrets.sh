#!/usr/bin/bash
# Set KUBESEAL_ARGS to pass extra arguments to kubeseal, e.g. KUBESEAL_ARGS="--context griffin"
script_dir=$(dirname $(realpath $0))

# https://github.com/lldap/lldap/blob/main/generate_secrets.sh
print_random () {
  LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 64
}

create_webhook_sealed_secret() {
    name="$1"
    key="$2"
    kubectl create secret generic \
        --dry-run=client \
        --namespace=argocd \
        $name \
        --from-literal=$key="$(print_random)" \
        --output=yaml |
    kubectl label --filename=- --local --output=yaml app.kubernetes.io/part-of=argocd |
    kubeseal ${KUBESEAL_ARGS:-} --format=yaml --sealed-secret-file=$script_dir/$name-secret.yaml
}

# Creates all secrets, or only the ones given as arguments.
# Replacing gitlab-webhook or github-webhook also requires updating the webhooks which use it.
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
    names=(gitlab-webhook github-webhook)
fi
for name in "${names[@]}"; do
    create_webhook_sealed_secret "$name" secret
done
