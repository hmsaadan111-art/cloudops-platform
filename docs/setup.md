# Setup guide

## Prerequisites

- AWS account with admin access for the first run
- Terraform 1.6+, AWS CLI v2, kubectl 1.30, Helm 3, Docker
- A GitHub repository for this code (or a Jenkins controller)
- Ansible 2.15+ if you manage Linux hosts outside Kubernetes

## 1. Remote state (once per AWS account)

```bash
cd terraform/bootstrap
terraform init && terraform apply
```

Note the `state_bucket` and `lock_table` outputs and export them:

```bash
export TF_STATE_BUCKET=cloudops-tfstate-123456789012
export TF_LOCK_TABLE=cloudops-tf-lock
```

## 2. Create an environment

```bash
cp terraform/environments/dev/dev.tfvars.example terraform/environments/dev/dev.tfvars
# set github_repo and admin_cidrs
make tf-init ENV=dev
make tf-plan ENV=dev      # review the plan
make tf-apply ENV=dev     # roughly 15-20 minutes for EKS
```

Create **dev** first: it also creates the GitHub OIDC provider. For **prod**, pass that provider's ARN as `github_oidc_provider_arn`.

## 3. Cluster add-ons

```bash
aws eks update-kubeconfig --name cloudops-dev --region eu-west-2
kubectl create secret generic grafana-admin -n monitoring \
  --from-literal=admin-user=admin --from-literal=admin-password="$(openssl rand -base64 24)"
kubectl create secret generic alertmanager-config -n monitoring \
  --from-file=alertmanager.yaml=monitoring/alertmanager/alertmanager.yml
make addons ENV=dev
```

## 4. CI/CD

### GitHub Actions
1. In the repository settings create the environments `dev`, `prod` (add required reviewers to `prod`) and `plan`.
2. Add these **variables** per environment:
   - `AWS_DEPLOY_ROLE_ARN`: output `github_deploy_role_arn`
   - `APP_URL`: public URL of the API in that environment
   - `AWS_TERRAFORM_ROLE_ARN`, `TF_STATE_BUCKET`, `TF_LOCK_TABLE` for the Terraform workflow
3. Push to `main`: the CI workflow tests and scans, the Deploy workflow ships to dev. Run **Deploy** manually with `prod` to promote.

No AWS access keys are stored in GitHub. Jobs receive short-lived credentials through OIDC.

### Jenkins
Create a pipeline job pointing at `jenkins/Jenkinsfile`. The agent needs Docker, AWS CLI, kubectl, Terraform and Trivy, and an instance role that can assume the deploy role. Set `TF_STATE_BUCKET`, `TF_LOCK_TABLE` and `APP_URL` as global environment variables.

## 5. DNS and TLS

Request an ACM certificate for your domain, put its ARN in `k8s/base/ingress.yaml` (`alb.ingress.kubernetes.io/certificate-arn`) and set the hostnames in the overlays. Point a DNS record at the ALB address from `kubectl get ingress -n cloudops-dev`.

## 6. Linux hosts (optional)

```bash
cd ansible
ansible-galaxy collection install -r requirements.yml
ansible-playbook site.yml -i inventories/dev/hosts.yml --check --diff   # dry run
ansible-playbook site.yml -i inventories/dev/hosts.yml
```
