#!/bin/bash
# Runs instead of the image's scan and liberate loop, after liberate.sh has set up the config and database.
# Downloads from CDNs sometimes stall without the connection closing, and libation has no timeout for that,
# so restart a command when its process stops reading and writing files.
set -uo pipefail

# a working download writes the book as it arrives, while a stalled one only does the runtime's
# occasional few bytes of housekeeping io, so progress means at least MIN_PROGRESS_BYTES since the last
MIN_PROGRESS_BYTES=${MIN_PROGRESS_BYTES:-1048576}
STALL_SECONDS=${STALL_SECONDS:-300}
CHECK_SECONDS=${CHECK_SECONDS:-30}
MAX_ATTEMPTS=${MAX_ATTEMPTS:-5}
LIBATION_CLI=${LIBATION_CLI:-/libation/LibationCli}
# libation has no progress output when stdout isn't a terminal, so log it from the download state files
# liberate.sh sets InProgress to /tmp, downloads keep WritePosition and ContentLength in <asin>.json
DOWNLOADS_DIR=${DOWNLOADS_DIR:-/tmp/DownloadsInProgress}
PROGRESS_SECONDS=${PROGRESS_SECONDS:-60}
# liberate.sh copied Settings.json here, so changes don't reach the UI's settings
SETTINGS_FILE=${SETTINGS_FILE:-${LIBATION_CONFIG_INTERNAL:-/config-internal}/Settings.json}
# config/settings.json, the same settings install-libation.sh restores for the ui
MANAGED_SETTINGS_FILE=${MANAGED_SETTINGS_FILE:-/managed-settings/settings.json}
# failed books are reported on stderr, printed after each attempt
STDERR_FILE=${STDERR_FILE:-/tmp/liberate-stderr.log}
# the libation image has no jq, so it's mounted from the jq image
JQ=${JQ:-/tools/jq/jq}

log() {
  printf "%s %s: %s\n" "$(date '+%F %T')" "$1" "$2"
}

# total bytes read and written through files, sockets aren't counted
io_bytes() {
  awk '/^(rchar|wchar):/ { total += $2 } END { print total }' "/proc/$1/io" 2>/dev/null
}

# log downloads updated within STALL_SECONDS, skipping state left behind by earlier failures
log_progress() {
  local file line
  while IFS= read -r file; do
    line=$("$JQ" -r --arg asin "$(basename "$file" .json)" \
      'select(.ContentLength > 0) | "\($asin) \(.WritePosition / 1048576 | floor)/\(.ContentLength / 1048576 | floor) MiB (\(.WritePosition * 100 / .ContentLength | floor)%)"' \
      "$file" 2>/dev/null)
    [[ -n "$line" ]] && log "info" "$line"
  done < <(find "$DOWNLOADS_DIR" -maxdepth 1 -name '*.json' -newermt "-${STALL_SECONDS} seconds" 2>/dev/null)
}

# run a command, restarting it after STALL_SECONDS without progress, up to MAX_ATTEMPTS times
# fails if the command exits non-zero or its last attempt wrote to stderr
run_watched() {
  local attempt pid progress current idle elapsed status
  for attempt in $(seq 1 "$MAX_ATTEMPTS"); do
    "$@" 2>"$STDERR_FILE" &
    pid=$!
    progress=0
    idle=0
    elapsed=0
    # poll every second so a quick command isn't delayed until the next check
    while kill -0 "$pid" 2>/dev/null; do
      sleep 1
      elapsed=$((elapsed + 1))
      (( elapsed % PROGRESS_SECONDS == 0 )) && log_progress
      (( elapsed % CHECK_SECONDS == 0 )) || continue
      current=$(io_bytes "$pid")
      [[ -n "$current" ]] || continue
      if (( current - progress >= MIN_PROGRESS_BYTES )); then
        idle=0
        progress=$current
      else
        idle=$((idle + CHECK_SECONDS))
      fi
      if (( idle >= STALL_SECONDS )); then
        log "WARNING" "libation made no progress for ${idle}s, restarting (attempt ${attempt}/${MAX_ATTEMPTS})"
        kill -TERM "$pid"
        for _ in $(seq 1 30); do
          kill -0 "$pid" 2>/dev/null || break
          sleep 1
        done
        kill -KILL "$pid" 2>/dev/null
        break
      fi
    done
    wait "$pid"
    status=$?
    # printed afterwards, the libation log on stdout has the failures in order, with the failed step and exception
    cat "$STDERR_FILE" >&2
    if (( idle < STALL_SECONDS )); then
      if (( status != 0 )); then
        log "ERROR" "libation exited with status ${status}"
        return "$status"
      fi
      if [[ -s "$STDERR_FILE" ]]; then
        log "ERROR" "libation reported errors"
        return 1
      fi
      return 0
    fi
  done
  log "ERROR" "libation stalled ${MAX_ATTEMPTS} times, giving up"
  return 1
}

# log titles audible refused to download, including earlier runs, which liberate skips until their retry time
# never fails, so the job's result only depends on scan and liberate
log_failures() {
  log "info" "listing failed downloads"
  # print the table as is instead of parsing it, so changes to its columns don't matter
  # libation masks account emails in its log, but not in this table
  timeout 60 "$LIBATION_CLI" list-failures | sed -E 's/[^ ]+@[^ ]+/[email]/g' \
    || log "WARNING" "can't list failed downloads"
}

# log to the job's output instead of Log.log on the config volume, the CLI's own errors are one line
# like "Decrypt failed", the cause and exception are only in the log
# stdout, not stderr, so stderr is still only failures reported by liberate
# no theme, the default writes color codes
# apply managed settings, so changes in git don't wait for the ui to start and apply them
"$JQ" --slurpfile managed "$MANAGED_SETTINGS_FILE" '. + $managed[0] | .Serilog.WriteTo = [{
  Name: "Console",
  Args: {
    outputTemplate: "{Timestamp:yyyy-MM-dd HH:mm:ss} [{Level:u3}] {Message:lj}{NewLine}{Exception}",
    theme: "Serilog.Sinks.SystemConsole.Themes.ConsoleTheme::None, Serilog.Sinks.Console"
  }
}]' "$SETTINGS_FILE" > "${SETTINGS_FILE}.tmp" && mv "${SETTINGS_FILE}.tmp" "$SETTINGS_FILE" || exit 1

log "info" "scanning accounts"
# not watched: scan waits on api requests, which time out, and writes little to files while it waits
if ! "$LIBATION_CLI" scan; then
  log "ERROR" "scan failed, skipping liberate"
  exit 1
fi

log "info" "liberating books"
run_watched "$LIBATION_CLI" liberate
liberate_status=$?
log_failures
exit "$liberate_status"
