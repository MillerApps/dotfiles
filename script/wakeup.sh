#!/bin/bash
set -euo pipefail

# A new cable needs its full five seconds even if a wake job is already running.
# Repeated wake notifications leave the existing job alone.
job="gui/$UID/org.nix-community.home.sidecar-reconnect"
case ${1:-} in
    --usb) exec /bin/launchctl kickstart -k "$job" ;;
    --reconnect) ;;
    *) exec /bin/launchctl kickstart "$job" ;;
esac

/bin/sleep 5
wired=$(/usr/bin/timeout -f -k 1 5 /opt/homebrew/bin/sidecarctl status --json |
    /usr/bin/jq -r 'any(.sessions[]; .connection == "wired")')
[[ "$wired" == false ]] || exit 0

# Wired mode checks USB before replacing a wireless session and never tries Wi-Fi.
/usr/bin/timeout -f -k 1 120 /opt/homebrew/bin/sidecarctl connect --connection wired --retries 10 || {
    result=$?
    case "$result" in
        2|8) exit 0 ;; # No reachable iPad or no USB cable.
        *) exit "$result" ;;
    esac
}
