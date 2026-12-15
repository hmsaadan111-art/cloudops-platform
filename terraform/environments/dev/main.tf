terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.60" }
    tls = { source = "hashicorp/tls", version = "~> 4.0" }
  }
  backend "s3" {
    # bucket and dynamodb_table are passed with -backend-config (see scripts/tf.sh)
    key     = "cloudops/dev/terraform.tfstate"
    region  = "eu-west-2"
    encrypt = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = local.tags
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name = "${var.project}-dev"
  azs  = slice(data.aws_availability_zones.available.names, 0, 3)
  tags = {
    Project     = var.project
    Environment = "dev"
    ManagedBy   = "terraform"
    Owner       = var.owner
  }
}

module "network" {
  source             = "../../modules/network"
  name               = local.name
  cidr               = "10.10.0.0/16"
  azs                = local.azs
  single_nat_gateway = true
  tags               = local.tags
}

module "ecr" {
  source       = "../../modules/ecr"
  repositories = ["${var.project}-dev/api"]
  tags         = local.tags
}

module "github_oidc" {
  source                = "../../modules/github-oidc"
  role_name             = "${local.name}-github-deploy"
  github_repo           = var.github_repo
  allowed_subjects      = ["environment:dev"]
  ecr_repository_arns   = module.ecr.repository_arns
  create_provider       = true
  existing_provider_arn = var.github_oidc_provider_arn
  tags                  = local.tags
}

module "eks" {
  source              = "../../modules/eks"
  cluster_name        = local.name
  cluster_version     = var.cluster_version
  vpc_id              = module.network.vpc_id
  private_subnets     = module.network.private_subnets
  admin_cidrs         = var.admin_cidrs
  node_instance_types = ["t3.medium"]
  node_capacity_type  = "SPOT"
  node_min            = 1
  node_max            = 3
  node_desired        = 2
  tags                = local.tags

  access_entries = {
    github_deploy = {
      principal_arn = module.github_oidc.role_arn
      policy_associations = {
        deploy = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
          access_scope = { type = "namespace", namespaces = ["cloudops-dev"] }
        }
      }
    }
  }
}
