#!/usr/bin/env bash
# Thin wrapper around terraform for one environment.
# Usage: scripts/tf.sh <dev|prod> <init|plan|apply|destroy|output> [extra args]
set -euo pipefail

ENV="${1:?environment (dev|prod) required}"
CMD="${2:?command required}"
shift 2

DIR="$(cd "$(dirname "$0")/.." && pwd)/terraform/environments/${ENV}"
[[ -d "$DIR" ]] || { echo "Unknown environment: $ENV" >&2; exit 1; }

: "${TF_STATE_BUCKET:?set TF_STATE_BUCKET (output of terraform/bootstrap)}"
: "${TF_LOCK_TABLE:=cloudops-tf-lock}"

cd "$DIR"
case "$CMD" in
  init)
    terraform init -input=false \
      -backend-config="bucket=${TF_STATE_BUCKET}" \
      -backend-config="dynamodb_table=${TF_LOCK_TABLE}" "$@"
    ;;
  plan)    terraform plan -input=false -var-file="${ENV}.tfvars" -out=tfplan "$@" ;;
  apply)   terraform apply -input=false tfplan "$@" ;;
  destroy)
    if [[ "$ENV" == "prod" ]]; then
      read -r -p "Type the word 'destroy-prod' to confirm: " answer
      [[ "$answer" == "destroy-prod" ]] || { echo "Aborted."; exit 1; }
    fi
    terraform destroy -input=false -var-file="${ENV}.tfvars" "$@"
    ;;
  output)  terraform output "$@" ;;
  *) echo "Unknown command: $CMD" >&2; exit 1 ;;
esac
