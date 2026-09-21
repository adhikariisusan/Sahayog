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

# GEOAPIFY_API_KEY is the mobile app's map-tile key — a client-facing key by
# necessity (a slippy map requests tiles directly from the device), unlike
# the *server-side* GEOAPIFY_API_KEY in backend/.env that powers address
# search (never sent to this app). NEVER hardcode the real value in this
# file — it's tracked in git. Export it once in your shell profile and every
# run picks it up automatically; passing it inline (`GEOAPIFY_API_KEY=... ./run_device.sh`)
# overrides that for a single run. Either way it's carried forward from the
# previous dev.json (itself gitignored) if this run doesn't set it, so you
# don't have to re-export it every time.
PREV_KEY=""
if [ -f dev.json ]; then
  PREV_KEY="$(python3 -c "import json,sys
try:
    print(json.load(open('dev.json')).get('GEOAPIFY_API_KEY', ''))
except Exception:
    pass" 2>/dev/null || true)"
fi
GEOAPIFY_API_KEY="${GEOAPIFY_API_KEY:-$PREV_KEY}"

# GOOGLE_WEB_CLIENT_ID: same carry-forward pattern — the Web OAuth client ID
# from Firebase console (Authentication -> Sign-in method -> Google -> Web
# SDK configuration), passed to google_sign_in as serverClientId. Not a
# secret (it's a public OAuth client identifier, not a key), but kept out of
# this tracked file the same way for consistency.
PREV_GOOGLE_CLIENT_ID=""
if [ -f dev.json ]; then
  PREV_GOOGLE_CLIENT_ID="$(python3 -c "import json,sys
try:
    print(json.load(open('dev.json')).get('GOOGLE_WEB_CLIENT_ID', ''))
except Exception:
    pass" 2>/dev/null || true)"
fi
GOOGLE_WEB_CLIENT_ID="${GOOGLE_WEB_CLIENT_ID:-$PREV_GOOGLE_CLIENT_ID}"

python3 - "$IP" "$PORT" "$GEOAPIFY_API_KEY" "$GOOGLE_WEB_CLIENT_ID" <<'PY' > dev.json
import json, sys
ip, port, key, google_client_id = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
json.dump(
    {
        "API_BASE_URL": f"http://{ip}:{port}",
        "GEOAPIFY_API_KEY": key,
        "GOOGLE_WEB_CLIENT_ID": google_client_id,
    },
    sys.stdout,
    indent=2,
)
print()
PY

echo "API_BASE_URL = http://$IP:$PORT"
if [ -z "$GEOAPIFY_API_KEY" ]; then
  echo "GEOAPIFY_API_KEY is not set — maps fall back to plain OpenStreetMap tiles." >&2
  echo "  Set it once: export GEOAPIFY_API_KEY=your-tile-key" >&2
fi
if [ -z "$GOOGLE_WEB_CLIENT_ID" ]; then
  echo "GOOGLE_WEB_CLIENT_ID is not set — Google sign-in will show an error." >&2
  echo "  Set it once: export GOOGLE_WEB_CLIENT_ID=your-id.apps.googleusercontent.com" >&2
fi

if ! curl -s -m 5 -o /dev/null "http://$IP:$PORT/docs"; then
  echo "WARNING: the backend is not answering on http://$IP:$PORT" >&2
  echo "         Start it, and make sure it binds 0.0.0.0 (not 127.0.0.1)." >&2
fi

exec flutter run --dart-define-from-file=dev.json "$@"
