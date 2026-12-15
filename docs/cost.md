# Cost notes

Indicative monthly figures for eu-west-2 at on-demand list prices. Check the AWS Pricing Calculator for your region and usage.

| Item | dev | prod |
|---|---|---|
| EKS control plane | 1 cluster | 1 cluster |
| Worker nodes | 2 × t3.medium (Spot) | 3 × m6i.large (On-Demand) |
| NAT gateways | 1 | 3 (one per AZ) |
| Application Load Balancer | 1 | 1 |
| EBS for Prometheus, Grafana, Elasticsearch | ~360 GB gp3 | ~360 GB gp3 |

Levers to reduce cost:
- dev uses a single NAT gateway and Spot nodes (already configured).
- Scale dev to zero outside working hours with a scheduled change of the node group size.
- Give dev smaller volumes (e.g. 1 Elasticsearch replica, 20 GB) by overriding the Helm values.
- Shorten Prometheus retention or Elasticsearch storage if 15 days and 100 GB per node are more than you need.
- For very small workloads, Amazon Managed Prometheus/Grafana or OpenSearch Service can be cheaper than running them in-cluster.
