variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "bucket_name" {
  description = "Nome globalmente único do bucket"
  type        = string
}

variable "tags" {
  type    = map(string)
  default = {}
}