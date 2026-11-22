# Démo 4 — Créer sa première infrastructure AWS avec Terraform — Solution

## Architecture

```text
VPC 10.10.0.0/16
 └── Subnet 10.10.1.0/24
      └── Security Group
           └── EC2 t3.micro
```

# 1. AMI Amazon Linux 2023

```hcl
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}
```

# 2. VPC

```hcl
resource "aws_vpc" "main" {
  cidr_block           = "10.10.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "mooc-iac-vpc" }
}
```

# 3. Subnet

```hcl
resource "aws_subnet" "app" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.10.1.0/24"
  map_public_ip_on_launch = false

  tags = { Name = "mooc-iac-subnet" }
}
```

# 4. Security Group

```hcl
resource "aws_security_group" "app" {
  name_prefix = "mooc-iac-"
  description = "Security group for the IaC MOOC demo"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "mooc-iac-sg" }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.app.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
```

# 5. EC2

```hcl
resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.app.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = false

  tags = {
    Name        = "mooc-iac-instance"
    Environment = "demo"
  }
}
```

# 6. Vérification et plan

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform graph > graph.dot
```

# 7. Application

```bash
terraform apply
terraform output
```

# 8. Modification

Passer par exemple à :

```hcl
Environment = "demo-updated"
```

Puis :

```bash
terraform plan
terraform apply
```

Le changement de tag est appliqué sur place.

# 9. Prendre du recul

Le graphe de références permet à Terraform de calculer automatiquement l'ordre de création et de destruction.

# 10. Nettoyage

```bash
terraform plan -destroy
terraform destroy
```
