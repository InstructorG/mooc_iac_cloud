variable "aws_region" {
  type    = string
  default = "eu-west-3"
}

variable "environment" {
  type        = string
  description = "Environment name"
  # TODO : ajouter une validation pour dev/prod
}

variable "vpc_cidr" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "instance_type" {
  type = string
}
