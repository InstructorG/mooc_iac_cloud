mock_provider "aws" {}

run "dev_configuration" {
  command = plan

  variables {
    environment   = "dev"
    vpc_cidr      = "10.40.0.0/16"
    subnet_cidr   = "10.40.1.0/24"
    instance_type = "t3.micro"
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.micro"
    error_message = "DEV must use t3.micro."
  }

  assert {
    condition     = aws_instance.app.tags["Environment"] == "dev"
    error_message = "DEV instance must be tagged dev."
  }
}

run "prod_configuration" {
  command = plan

  variables {
    environment   = "prod"
    vpc_cidr      = "10.41.0.0/16"
    subnet_cidr   = "10.41.1.0/24"
    instance_type = "t3.large" # erreur volontaire
  }

  assert {
    condition     = aws_instance.app.instance_type == "t3.small"
    error_message = "PROD must use t3.small."
  }
}
