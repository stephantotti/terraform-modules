aws_region   = "us-east-1"
project_name = "minha-app"
environment  = "dev"

vpc_cidr             = "10.0.0.0/16"
public_subnet_cidrs  = ["10.0.0.0/24", "10.0.1.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
availability_zones   = ["us-east-1a", "us-east-1b"]

kubernetes_version  = "1.30"
node_instance_types = ["t3.medium"]
desired_size        = 1
min_size            = 1
max_size            = 2

bucket_name = "minha-app-dev-bucket-xyz"