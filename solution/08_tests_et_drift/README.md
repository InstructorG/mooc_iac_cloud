# Démo 8 — Tests et drift — Solution

# 1. Contrôles de base

```bash
terraform init
terraform fmt -check -recursive
terraform validate
```

# 2. Premier test

```bash
terraform test
```

Le test PROD échoue parce que le run fournit :

```hcl
instance_type = "t3.large"
```

alors que l'assertion attend :

```hcl
aws_instance.app.instance_type == "t3.small"
```

Dans la branche solution, `tests/infrastructure.tftest.hcl` contient déjà la valeur corrigée `t3.small`.

```bash
terraform test
```

Tous les tests doivent réussir.

# 3. Déploiement DEV

```bash
terraform plan  -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars
```

# 4. Drift

```bash
INSTANCE_ID=$(terraform output -raw instance_id)
aws ec2 create-tags \
  --resources "$INSTANCE_ID" \
  --tags Key=Environment,Value=manual-change

terraform plan -var-file=dev.tfvars
```

Terraform propose de remettre le tag `Environment` à `dev`.

# 5. Réconciliation

```bash
terraform apply -var-file=dev.tfvars
```

# 6. Nettoyage

```bash
terraform destroy -var-file=dev.tfvars
```
