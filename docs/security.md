# Security

- **No long-lived keys in CI.** GitHub Actions uses OIDC to assume a deploy role scoped to one repository and environment. Jenkins uses its instance role.
- **Least privilege.** The deploy role can push to its own ECR repository and edit only its own namespace in EKS.
- **Network.** Nodes run in private subnets. The Kubernetes API is restricted to `admin_cidrs`. Namespaces default-deny traffic with NetworkPolicies. VPC flow logs go to CloudWatch.
- **Workloads.** Restricted Pod Security Standard, non-root user, read-only root filesystem, all Linux capabilities dropped, no service-account token mounted.
- **Supply chain.** Tests run inside the image build. Trivy blocks images with fixable HIGH/CRITICAL CVEs. ECR scans on push and tags are immutable. tfsec scans Terraform on every PR.
- **Data at rest.** Terraform state is in an encrypted, versioned, private S3 bucket. EBS volumes, ECR and Kubernetes secrets are encrypted.
- **Hosts.** Ansible enforces key-only SSH, no root login, a default-deny firewall, fail2ban and automatic security updates.
- **TLS.** The ALB terminates TLS 1.2+/1.3 with an ACM certificate and redirects HTTP to HTTPS.
- **Secrets.** Grafana and Alertmanager credentials are Kubernetes secrets created at setup, never committed. For application secrets, add AWS Secrets Manager with the External Secrets Operator.
