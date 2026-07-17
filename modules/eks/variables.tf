variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "kubernetes_version" {
  description = "Versão do Kubernetes no cluster EKS"
  type        = string
  default     = "1.30"
}

variable "cluster_role_arn" {
  description = "ARN da role IAM do control plane (vem do módulo iam)"
  type        = string
}

variable "node_role_arn" {
  description = "ARN da role IAM dos nodes (vem do módulo iam)"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets onde o cluster/nodes serão criados (vem do módulo network)"
  type        = list(string)
}

variable "node_instance_types" {
  description = "Tipos de instância dos nodes"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "desired_size" {
  type    = number
  default = 2
}

variable "min_size" {
  type    = number
  default = 1
}

variable "max_size" {
  type    = number
  default = 3
}

variable "tags" {
  type    = map(string)
  default = {}
}