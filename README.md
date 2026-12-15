# CloudOps Platform

Production-ready AWS platform for containerised services: infrastructure as code, Kubernetes on EKS, CI/CD in both GitHub Actions and Jenkins, configuration management with Ansible, and full observability with Prometheus, Grafana and the ELK stack.

A small sample API (`app/`) is included so every part of the pipeline can be exercised end to end. Swap it for your own service by replacing the `app/` folder and the image name.

## What's inside

| Requirement | Where | What it does |
|---|---|---|
| AWS infrastructure | `terraform/` | VPC across 3 AZs (public, private and database subnets, NAT, flow logs), EKS with managed nodes, ECR, IAM roles, encrypted remote state |
| Docker | `app/Dockerfile`, `docker-compose.yml` | Multi-stage build that runs the tests, non-root user, healthcheck, read-only root; full local stack in one command |
| Kubernetes | `k8s/` | Kustomize base with dev/prod overlays: rolling updates with zero downtime, HPA, PodDisruptionBudget, NetworkPolicies, restricted Pod Security, ALB ingress with TLS |
| CI/CD (GitHub Actions) | `.github/workflows/` | Tests, linting, Terraform validate and tfsec, image build, Trivy scan, smoke test, OIDC deploy to EKS with automatic rollback, Terraform plan on PRs |
| CI/CD (Jenkins) | `jenkins/Jenkinsfile` | Same pipeline as a declarative Jenkinsfile with manual approval for production |
| Infrastructure as Code | `terraform/modules`, `terraform/environments` | Reusable modules, separate dev and prod state, S3 + DynamoDB locking |
| Configuration management | `ansible/` | Hardened Linux baseline (SSH, firewall, fail2ban, auto updates, sysctl), Docker, node_exporter, Filebeat |
| Linux & Bash | `scripts/` | Deploy, rollback, smoke test, Terraform wrapper, cluster add-ons installer (all `set -euo pipefail`) |
| Monitoring | `monitoring/prometheus`, `monitoring/grafana` | Metrics scraping, alert rules (availability, error rate, latency, disk, CPU), Slack routing, ready-made Grafana dashboard |
| Logging | `monitoring/elk` | Structured JSON logs shipped by Filebeat to Logstash/Elasticsearch, searchable in Kibana |
| Documentation | `docs/` | Architecture, step-by-step setup, runbook, security and cost notes |

## Architecture

```mermaid
flowchart LR
  dev[Developer] -->|push / PR| gh[GitHub]
  gh --> ci[GitHub Actions or Jenkins]
  ci -->|tests, scans| ci
  ci -->|OIDC role| ecr[(Amazon ECR)]
  ci -->|kubectl apply| eks
  ci -->|terraform plan/apply| tf[Terraform]
  tf --> aws

  subgraph aws[AWS account]
    subgraph vpc[VPC, 3 availability zones]
      alb[Application Load Balancer] --> eks
      subgraph eks[EKS cluster, private subnets]
        api[cloudops-api pods + HPA]
        prom[Prometheus + Alertmanager]
        graf[Grafana]
        elk[Elasticsearch + Kibana]
        fb[Filebeat DaemonSet]
      end
    end
    s3[(S3 state + DynamoDB lock)]
  end

  users[Users] --> alb
  prom -->|scrape| api
  fb -->|logs| elk
  prom -->|alerts| slack[Slack]
```

## Quick start (local, no AWS needed)

```bash
make test        # unit tests
make up          # API + Prometheus + Grafana + ELK
curl localhost:8080/
```

Grafana: http://localhost:3000 (dashboard "CloudOps API"), Kibana: http://localhost:5601, Prometheus: http://localhost:9090.

## Deploying to AWS

Full walkthrough in [docs/setup.md](docs/setup.md). In short:

```bash
terraform -chdir=terraform/bootstrap init && terraform -chdir=terraform/bootstrap apply   # once per account
export TF_STATE_BUCKET=<bucket from bootstrap output>
cp terraform/environments/dev/dev.tfvars.example terraform/environments/dev/dev.tfvars    # edit values
make tf-init tf-plan tf-apply ENV=dev
aws eks update-kubeconfig --name cloudops-dev --region eu-west-2
make addons ENV=dev
git push origin main             # GitHub Actions builds, scans and deploys to dev
```

Production deploys run from the **Deploy** workflow (or Jenkins) and wait for an approval.

## Repository layout

```
app/                  sample service, tests, Dockerfile
terraform/            bootstrap, reusable modules, dev and prod environments
k8s/                  kustomize base and overlays
.github/workflows/    CI, deploy and Terraform pipelines
jenkins/              Jenkinsfile
ansible/              playbook, roles and inventories for Linux hosts
monitoring/           Prometheus, Alertmanager, Grafana, ELK and Helm values
scripts/              deploy, rollback, smoke test and helper scripts
docs/                 architecture, setup, runbook, security, cost
```
