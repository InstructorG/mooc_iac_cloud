module "dev" {
  source = "./modules/compute"

  project_name  = "mooc-iac"
  environment   = "dev"
  vpc_cidr      = "10.30.0.0/16"
  subnet_cidr   = "10.30.1.0/24"
  instance_type = "t3.micro"
}

module "prod" {
  source = "./modules/compute"

  project_name  = "mooc-iac"
  environment   = "prod"
  vpc_cidr      = "10.31.0.0/16"
  subnet_cidr   = "10.31.1.0/24"
  instance_type = "t3.small"
}
