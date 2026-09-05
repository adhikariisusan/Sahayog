#!/usr/bin/env bash
# Runs the app on a connected device, pointed at the backend on this Mac.
#
# The Mac's LAN address changes whenever DHCP hands out a new lease or you
# join a different network, and a stale address shows up in the app as
# "No internet connection" — so detect it at run time rather than hardcoding.
set -euo pipefail

IP="$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)"
if [ -z "$IP" ]; then
  echo "No Wi-Fi address found. Is this Mac on a network?" >&2
  exit 1
fi

PORT="${PORT:-8000}"
printf '{\n  "API_BASE_URL": "http://%s:%s"\n}\n' "$IP" "$PORT" > dev.json
echo "API_BASE_URL = http://$IP:$PORT"

if ! curl -s -m 5 -o /dev/null "http://$IP:$PORT/docs"; then
  echo "WARNING: the backend is not answering on http://$IP:$PORT" >&2
  echo "         Start it, and make sure it binds 0.0.0.0 (not 127.0.0.1)." >&2
fi

exec flutter run --dart-define-from-file=dev.json "$@"
