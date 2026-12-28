#!/usr/bin/bash
# Usage: create-sealed-secret-user-details.sh <user id>
# Adds or replaces the name and email of one user. Other users in the secret aren't changed.
# Set KUBESEAL_ARGS to pass extra arguments to kubeseal, e.g. KUBESEAL_ARGS="--context griffin"
set -e -o pipefail
script_dir=$(dirname $(realpath $0))
output_file="$script_dir/resources/sealed-secret-user-details.yaml"
user_id="${1:?Usage: $0 <user id>}"

read -r -p "email > " email
read -r -p "first name > " first_name
read -r -p "last name > " last_name
read -r -p "display name [$first_name $last_name] > " display_name
display_name="${display_name:-$first_name $last_name}"

if [ -e "$output_file" ]; then
  output_arg="--merge-into=$output_file"
else
  output_arg="--sealed-secret-file=$output_file"
fi

jq -n \
    --arg email "$email" \
    --arg displayName "$display_name" \
    --arg firstName "$first_name" \
    --arg lastName "$last_name" \
    '$ARGS.named' |
kubectl create secret generic \
    --dry-run=client \
    --namespace=auth \
    lldap-user-details \
    --from-file="$user_id.json=/dev/stdin" \
    --output=yaml |
kubeseal ${KUBESEAL_ARGS:-} --format=yaml "$output_arg"
