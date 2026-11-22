# Démo 5 — Déployer DEV et PROD à partir du même code — Solution

# 1. Validation de l'environnement

```hcl
validation {
  condition     = contains(["dev", "prod"], var.environment)
  error_message = "environment must be dev or prod."
}
```

# 2. Convention de nommage

```hcl
locals {
  name_prefix = "mooc-iac-${var.environment}"
}
```

# 3. Paramétrage

La solution complète se trouve dans `main.tf` et `variables.tf`.

# 4. DEV

```bash
terraform init
terraform workspace new dev
# si le workspace existe déjà : terraform workspace select dev
terraform plan  -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

# 5. PROD

```bash
terraform workspace new prod
# si le workspace existe déjà : terraform workspace select prod
terraform plan  -var-file=prod.tfvars
terraform apply -var-file=prod.tfvars
```

# 6. Comparaison

```bash
terraform workspace list
terraform workspace select dev
terraform output
terraform workspace select prod
terraform output
```

# 7. Prendre du recul

Le même code produit deux environnements paramétrés différemment. Les workspaces servent ici uniquement à conserver deux states locaux indépendants pendant la démonstration.

# 8. Nettoyage

```bash
terraform workspace select prod
terraform destroy -var-file=prod.tfvars
terraform workspace select dev
terraform destroy -var-file=dev.tfvars
terraform workspace select default
terraform workspace delete dev
terraform workspace delete prod
```
