output "vpc_id" { value = module.network.vpc_id }
output "cluster_name" { value = module.eks.cluster_name }
output "cluster_endpoint" { value = module.eks.cluster_endpoint }
output "ecr_repository_urls" { value = module.ecr.repository_urls }
output "github_deploy_role_arn" { value = module.github_oidc.role_arn }
output "lb_controller_role_arn" { value = module.eks.lb_controller_role_arn }
