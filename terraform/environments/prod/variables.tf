variable "region" {
  type    = string
  default = "eu-west-2"
}
variable "project" {
  type    = string
  default = "cloudops"
}
variable "owner" {
  type    = string
  default = "platform-team"
}
variable "cluster_version" {
  type    = string
  default = "1.30"
}
variable "github_repo" {
  description = "owner/repo that is allowed to deploy, e.g. acme/cloudops-platform"
  type        = string
}
variable "github_oidc_provider_arn" {
  description = "Only needed when the OIDC provider already exists in the account (created by the dev stack)."
  type        = string
  default     = ""
}
variable "admin_cidrs" {
  description = "Office/VPN CIDRs allowed to reach the Kubernetes API."
  type        = list(string)
}
