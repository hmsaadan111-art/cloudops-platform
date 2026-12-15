#!/usr/bin/env bash
# Installs the cluster-level tooling with Helm:
#   - AWS Load Balancer Controller (ALB ingress)
#   - metrics-server (HPA)
#   - kube-prometheus-stack (Prometheus, Alertmanager, Grafana)
#   - Elasticsearch, Kibana and Filebeat (ELK logging)
# Usage: scripts/install-cluster-addons.sh <dev|prod>
set -euo pipefail

ENV="${1:?environment required}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLUSTER="cloudops-${ENV}"
REGION="${AWS_REGION:-eu-west-2}"

LB_ROLE_ARN="$(terraform -chdir="$ROOT/terraform/environments/$ENV" output -raw lb_controller_role_arn)"
VPC_ID="$(terraform -chdir="$ROOT/terraform/environments/$ENV" output -raw vpc_id)"

helm repo add eks https://aws.github.io/eks-charts
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add elastic https://helm.elastic.co
helm repo update

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system --version 1.8.2 \
  --set clusterName="$CLUSTER" --set region="$REGION" --set vpcId="$VPC_ID" \
  --set serviceAccount.name=aws-load-balancer-controller \
  --set "serviceAccount.annotations.eks\.amazonaws\.com/role-arn=${LB_ROLE_ARN}" --wait

helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --wait

kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl create configmap cloudops-dashboard -n monitoring \
  --from-file="$ROOT/monitoring/grafana/dashboards/cloudops-api.json" \
  --dry-run=client -o yaml | kubectl label --local -f - grafana_dashboard=1 -o yaml | kubectl apply -f -

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  -n monitoring --version 61.9.0 \
  -f "$ROOT/monitoring/helm/kube-prometheus-stack.values.yaml" --wait

kubectl apply -n monitoring -f "$ROOT/monitoring/prometheus/prometheus-rule.yaml"

kubectl create namespace logging --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install elasticsearch elastic/elasticsearch -n logging --version 8.5.1 \
  -f "$ROOT/monitoring/helm/elasticsearch.values.yaml" --wait
helm upgrade --install kibana elastic/kibana -n logging --version 8.5.1 --wait
helm upgrade --install filebeat elastic/filebeat -n logging --version 8.5.1 \
  -f "$ROOT/monitoring/helm/filebeat.values.yaml" --wait

echo "Add-ons installed on ${CLUSTER}"
