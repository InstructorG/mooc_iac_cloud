data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

locals {
  # TODO : construire un préfixe commun à partir de l'environnement
  name_prefix = "................................"
}

# TODO : reprendre la topologie VPC / subnet / SG / EC2 de la démo précédente
# en remplaçant les valeurs codées en dur par les variables.
# ...
