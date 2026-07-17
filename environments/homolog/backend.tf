terraform {
  backend "s3" {
    bucket         = "minha-app-terraform-states"
    key            = "homolog/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}