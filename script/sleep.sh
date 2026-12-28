#!/bin/bash
set -o pipefail

# Sleep or unplugging the iPad can interrupt the initial wait or a retry.
/bin/launchctl kill SIGTERM "gui/$UID/org.nix-community.home.sidecar-reconnect" 2>/dev/null || true

# SleepWatcher waits for this hook. Bound both calls and target only a live session.
device=$(/usr/bin/timeout -k 0.2 0.5 /opt/homebrew/bin/sidecarctl status --json |
    /usr/bin/jq -r '.sessions[0].id // empty') || exit 0

if [[ -n "$device" ]]; then
    /usr/bin/timeout -k 0.2 1 /opt/homebrew/bin/sidecarctl disconnect "$device" || true
fi
