variable "cluster_name" { type = string }
variable "cluster_version" {
  type    = string
  default = "1.30"
}
variable "vpc_id" { type = string }
variable "private_subnets" { type = list(string) }
variable "admin_cidrs" {
  description = "CIDRs allowed to reach the public Kubernetes API endpoint."
  type        = list(string)
}
variable "node_instance_types" {
  type    = list(string)
  default = ["t3.large"]
}
variable "node_capacity_type" {
  type    = string
  default = "ON_DEMAND"
}
variable "node_min" {
  type    = number
  default = 2
}
variable "node_max" {
  type    = number
  default = 5
}
variable "node_desired" {
  type    = number
  default = 2
}
variable "access_entries" {
  type    = any
  default = {}
}
variable "tags" {
  type    = map(string)
  default = {}
}
