variable "project_name" {
  description = "Nome do projeto, usado em tags/nomes"
  type        = string
}

variable "environment" {
  description = "Nome do ambiente (dev, homolog, prod)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block da VPC"
  type        = string
}

variable "public_subnet_cidrs" {
  description = "Lista de CIDRs das subnets públicas"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Lista de CIDRs das subnets privadas"
  type        = list(string)
}

variable "availability_zones" {
  description = "AZs a serem usadas"
  type        = list(string)
}

variable "tags" {
  description = "Tags comuns aplicadas a todos os recursos"
  type        = map(string)
  default     = {}
}