#!/usr/bin/env bash
# Roll the API back to the previous ReplicaSet.
# Usage: scripts/rollback.sh <dev|prod> [revision]
set -euo pipefail

ENV="${1:?environment required}"
NS="cloudops-${ENV}"

kubectl rollout history deployment/cloudops-api -n "$NS"
if [[ -n "${2:-}" ]]; then
  kubectl rollout undo deployment/cloudops-api -n "$NS" --to-revision="$2"
else
  kubectl rollout undo deployment/cloudops-api -n "$NS"
fi
kubectl rollout status deployment/cloudops-api -n "$NS" --timeout=300s
echo "Rolled back ${NS}"
