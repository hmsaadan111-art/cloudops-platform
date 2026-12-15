#!/usr/bin/env bash
# Deploy a container image to an environment and wait for the rollout.
# Usage: scripts/deploy.sh <dev|prod> <image-uri>
set -euo pipefail

ENV="${1:?environment required}"
IMAGE="${2:?image uri required}"
NS="cloudops-${ENV}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Render the overlay with the new image without editing files in the repo
cp -r "$ROOT/k8s" "$WORK/"
(cd "$WORK/k8s/overlays/$ENV" && kubectl kustomize . > "$WORK/rendered.yaml")
sed -i "s#image: .*cloudops-${ENV}/api:.*#image: ${IMAGE}#" "$WORK/rendered.yaml"

echo "Deploying ${IMAGE} to ${NS}"
kubectl apply -f "$WORK/rendered.yaml"
kubectl annotate deployment/cloudops-api -n "$NS" \
  kubernetes.io/change-cause="deploy ${IMAGE##*:} at $(date -u +%FT%TZ)" --overwrite

if ! kubectl rollout status deployment/cloudops-api -n "$NS" --timeout=300s; then
  echo "Rollout did not complete in time" >&2
  kubectl get pods -n "$NS" -l app.kubernetes.io/name=cloudops-api >&2
  exit 1
fi
echo "Deployment complete"
