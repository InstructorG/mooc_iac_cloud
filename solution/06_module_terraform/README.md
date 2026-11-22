# Démo 6 — Créer et réutiliser un module Terraform — Solution

La solution complète se trouve dans :

```text
main.tf
modules/compute/main.tf
modules/compute/variables.tf
modules/compute/outputs.tf
```

# Exécution

Copier les fichiers solution vers leurs noms `.tf`, puis :

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
terraform output
```

Le module est utilisé deux fois :

```text
module.dev  → VPC + subnet + SG + EC2 t3.micro
module.prod → VPC + subnet + SG + EC2 t3.small
```

# Documentation optionnelle

```bash
terraform-docs markdown table ./modules/compute
```

# Nettoyage

```bash
terraform destroy
```
