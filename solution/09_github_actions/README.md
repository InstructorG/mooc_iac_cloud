# Démo 9 — GitHub Actions — Solution

Utiliser `.github/workflows/terraform.yml` comme workflow complet.

# Configuration GitHub

Variables :

```text
AWS_REGION=eu-west-3
TF_STATE_BUCKET=<nom du bucket S3 de state>
```

Secrets :

```text
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
```

# Séquence attendue sur Pull Request

```text
quality:
  terraform fmt -check -recursive
  terraform init -backend=false -input=false
  terraform validate
  terraform test

plan:
  configure AWS credentials
  terraform init + backend S3
  terraform plan -var-file=dev.tfvars
```

# Séquence attendue sur main

```text
quality
  ↓
apply (environment: production)
```

# Nettoyage

```bash
terraform init \
  -backend-config="bucket=<TF_STATE_BUCKET>" \
  -backend-config="region=eu-west-3"
terraform destroy -var-file=dev.tfvars
```
