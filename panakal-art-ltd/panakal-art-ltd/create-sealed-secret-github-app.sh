#!/usr/bin/bash
# Seals the credentials of a GitHub App as an ArgoCD repository credential template,
# used for every repository in the panakal-art-ltd organization.
script_dir=$(dirname $(realpath $0))

cat <<'EOF'
Go to https://github.com/organizations/panakal-art-ltd/settings/apps and select "New GitHub App"
  GitHub App name: a unique name, such as panakal-art-ltd-argocd
  Homepage URL: https://github.com/panakal-art-ltd/argocd
  Webhook: uncheck "Active"
  Repository permissions: Contents: Read-only (Metadata: Read-only is added automatically)
  Where can this GitHub App be installed?: Only on this account
Create the app, then:
  Note the "App ID" on the app's General page
  Under "Credentials" > "Key pairs", select "New key", which downloads a .pem file
  Select "Install App" and install it on panakal-art-ltd, for all repositories or the
    argocd repository and each application's repository
  The installation ID is the number at the end of the installation's settings URL:
    https://github.com/organizations/panakal-art-ltd/settings/installations/<installation ID>
EOF
read -e -p 'enter App ID > ' app_id
read -e -p 'enter installation ID > ' installation_id
read -e -p 'enter path to private key file (.pem) > ' private_key_file

kubectl create secret generic \
    --dry-run=client \
    --namespace=argocd \
    panakal-art-ltd-github-app \
    --from-literal=type=git \
    --from-literal=url=https://github.com/panakal-art-ltd \
    --from-literal=githubAppID="$app_id" \
    --from-literal=githubAppInstallationID="$installation_id" \
    --from-file=githubAppPrivateKey="${private_key_file/#\~/$HOME}" \
    --output=yaml |
kubectl label --filename=- --local --output=yaml argocd.argoproj.io/secret-type=repo-creds |
kubeseal --format=yaml --sealed-secret-file=$script_dir/templates/sealed-secret-github-app.yaml || exit 1

echo "Delete the private key file. A new one can be created under the app's Credentials > Key pairs."
