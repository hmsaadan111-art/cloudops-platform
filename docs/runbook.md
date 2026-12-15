# Runbook

## Deploy
- **Normal path:** merge to `main` → dev deploys automatically. Promote with the **Deploy** workflow (`prod`), which waits for approval.
- **Manual:** `make deploy ENV=prod IMAGE=<ecr-uri>:<sha>`

## Roll back
```bash
make rollback ENV=prod                    # previous release
./scripts/rollback.sh prod 7              # a specific revision (see `kubectl rollout history`)
```
The deploy pipeline rolls back automatically if the rollout or the smoke test fails.

## Alerts

| Alert | First checks |
|---|---|
| ApiDown | `kubectl get pods -n cloudops-prod`; `kubectl describe pod`; recent deploys in `kubectl rollout history` |
| ApiHighErrorRate | Kibana: filter `app.status >= 500`; compare with the last deploy time; roll back if it started with a release |
| ApiHighLatencyP95 | Grafana "CloudOps API" latency panel; `kubectl top pods`; is the HPA at `maxReplicas`? |
| NodeDiskAlmostFull | `df -h` on the node; `docker system prune` on CI agents (the Ansible cron does this weekly) |
| NodeHighCpu | `kubectl top nodes`; check whether the node group needs a larger `node_max` |

## Scaling
- Pods: HPA scales on CPU between `minReplicas` and `maxReplicas` (set per overlay).
- Nodes: change `node_min` / `node_max` / `node_desired` in the environment and apply Terraform.

## Logs
Kibana → index pattern `cloudops-logs-*`. Useful filters: `app.status >= 500`, `app.duration_ms > 500`, `kubernetes.pod.name : "cloudops-api*"`.

## Access
- Kubernetes: `aws eks update-kubeconfig --name cloudops-<env>`; access is granted through EKS access entries in Terraform, not the aws-auth ConfigMap.
- Grafana: `kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80`
- Kibana: `kubectl port-forward -n logging svc/kibana-kibana 5601`
