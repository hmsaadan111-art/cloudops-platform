#!/usr/bin/env bash
# Post-deploy checks against the public URL.
# Usage: scripts/smoke-test.sh https://api.example.com
set -euo pipefail

URL="${1:?base url required}"
URL="${URL%/}"
fail=0

check() {
  local path="$1" expect="$2" code
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${URL}${path}")"
  if [[ "$code" == "$expect" ]]; then
    echo "PASS ${path} -> ${code}"
  else
    echo "FAIL ${path} -> ${code} (expected ${expect})"
    fail=1
  fi
}

for i in $(seq 1 30); do
  curl -fs --max-time 5 "${URL}/healthz" >/dev/null && break
  echo "waiting for ${URL} (${i}/30)"; sleep 5
done

check /healthz 200
check /readyz 200
check / 200
check /not-a-route 404
exit "$fail"
