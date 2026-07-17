aws_region   = "us-east-1"
project_name = "minha-app"
environment  = "prod"

vpc_cidr             = "10.2.0.0/16"
public_subnet_cidrs  = ["10.2.0.0/24", "10.2.1.0/24"]
private_subnet_cidrs = ["10.2.10.0/24", "10.2.11.0/24"]
availability_zones   = ["us-east-1a", "us-east-1b", "us-east-1c"]

kubernetes_version  = "1.30"
node_instance_types = ["t3.large"]
desired_size        = 3
min_size            = 3
max_size            = 6

bucket_name = "minha-app-prod-bucket-xyz"