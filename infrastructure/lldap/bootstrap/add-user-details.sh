#!/bin/sh
# Adds names, emails, and passwords from secrets to users.json
set -e
users_in=$1
user_details_dir=$2
authelia_password_file=$3
users_out=$4

# <user id>.json files to an object with user id keys
details=$(jq -n 'reduce inputs as $user ({}; .[input_filename | split("/") | last | rtrimstr(".json")] = $user)' "$user_details_dir"/*.json)

# The bootstrap script deletes users which aren't in its config, so fail if any are incomplete.
# Read all users at once, since jq only fails for the last input otherwise.
jq -n --argjson details "$details" --arg pass "$(cat "$authelia_password_file")" '
  [
    inputs
    | . + ($details[.id] // {})
    | if .id == "authelia" then .password=$pass end
    | if all(.email, .displayName; . // "" | length > 0) then . else error("missing details for user \(.id)") end
  ][]
' "$users_in" > "$users_out"
echo "Updated user details in $users_out"
